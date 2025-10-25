# Battle Tank FFA - 개발자 참고 문서

이 문서는 AI 어시스턴트(Claude) 및 개발자가 프로젝트를 이해하고 작업할 때 참고할 수 있는 기술 상세 정보를 담고 있습니다.

## 📚 목차

1. [프로젝트 아키텍처](#프로젝트-아키텍처)
2. [핵심 시스템 상세](#핵심-시스템-상세)
3. [중요 이슈 및 해결책](#중요-이슈-및-해결책)
4. [코드 컨벤션](#코드-컨벤션)
5. [알려진 제약사항](#알려진-제약사항)
6. [디버깅 가이드](#디버깅-가이드)

---

## 프로젝트 아키텍처

### 파일 구조 및 역할

```
src/
├── ReplicatedStorage/          # 클라이언트-서버 공유 모듈
│   ├── Config.lua             # 게임 전역 설정 (맵, 탱크, 프롭)
│   ├── PropFactory.lua        # 나무/바위 생성 팩토리 패턴
│   └── utils.lua              # 공통 유틸리티 함수
│
├── ServerScriptService/        # 서버 전용 스크립트
│   ├── generateTerrain.server.lua      # 지형 생성 (서버 시작 시)
│   ├── propScatter.server.lua          # 프롭 배치
│   ├── tankSpawner.server.lua          # 탱크 스폰 및 리스폰
│   ├── tankHealthSystem.server.lua     # 탱크 체력 및 데미지
│   ├── autoSeatPlayers.server.lua      # 플레이어 자동 탑승
│   ├── clearMap.server.lua             # 맵 초기화 (개발 도구)
│   ├── setupSpawns.server.lua          # 스폰 포인트 설정
│   ├── QuickMapGen.server.lua          # Studio 편집 모드 맵 생성
│   └── SaveMapToEdit.server.lua        # 맵 저장 도구
│
└── StarterPlayer/
    └── StarterPlayerScripts/
        └── init.client.lua     # 클라이언트 초기화
```

### 실행 순서

1. **서버 시작** → `generateTerrain.server.lua` 실행 (지형 + 경계 벽)
2. **프롭 배치** → `propScatter.server.lua` (나무, 바위)
3. **탱크 스폰** → `tankSpawner.server.lua` (플레이어당 N대)
4. **체력 시스템** → `tankHealthSystem.server.lua` (데미지 감지)
5. **플레이어 접속** → `autoSeatPlayers.server.lua` (자동 탑승)

---

## 핵심 시스템 상세

### 1. 지형 생성 시스템 (generateTerrain.server.lua)

#### 원리

- **Perlin 노이즈 함수**: `sin`/`cos` 조합으로 유사 Perlin 노이즈 생성
- **중앙 블렌딩**: 중앙에서의 거리에 따라 평지와 노이즈 지형을 블렌드
- **습도 노이즈**: 별도의 노이즈로 진흙(Mud) vs 흙(Ground) 재질 결정

#### 핵심 함수

```lua
-- 높이 계산
function getTerrainHeight(x, z)
    local blendFactor = getCenterBlendFactor(x, z)  -- 0 (외곽) ~ 1 (중앙)
    local noiseHeight = BASE_HEIGHT + perlinNoise(...) * NOISE_AMPLITUDE
    local centerHeight = CENTER_HEIGHT
    return centerHeight * blendFactor + noiseHeight * (1 - blendFactor)
end
```

#### 성능 최적화

- `VOXEL_SIZE = 4`: 복셀 크기 (작을수록 정밀하지만 느림)
- 진행률 출력: 100 스터드마다 (너무 자주 출력하면 느려짐)
- `terrain:FillBlock()`: Roblox 네이티브 지형 생성 API

#### 설정값

```lua
Config.TERRAIN = {
    NOISE_SCALE = 0.02,        -- 작을수록 완만한 언덕
    NOISE_AMPLITUDE = 25,      -- 높이 변화폭
    BASE_HEIGHT = 20,          -- 기본 지면 높이
    CENTER_HEIGHT = 15,        -- 중앙 평지 높이
    CENTER_SMOOTHING = 30,     -- 평지 전환 부드러움
    VOXEL_SIZE = 4,            -- 복셀 해상도
}
```

---

### 2. 탱크 스폰 시스템 (tankSpawner.server.lua)

#### 중요 이슈 및 해결책

**문제 1: 탱크가 같은 위치에 스폰됨**

- **원인**: `isValidSpawnPosition()`이 `activeTanks`를 체크하지만, 두 번째 탱크 위치 계산 시 첫 번째 탱크가 아직 `activeTanks`에 없음
- **해결**: `reservedSpawnPositions` 딕셔너리 추가 - 위치를 계산하는 즉시 예약

```lua
-- Line 32
local reservedSpawnPositions = {}

-- Line 75-81
function isValidSpawnPosition(position, minDistance, ignoreTankId)
    -- 예약된 위치 체크
    for reservedTankId, reservedPos in pairs(reservedSpawnPositions) do
        if reservedTankId ~= ignoreTankId then
            if (position - reservedPos).Magnitude < minDistance then
                return false
            end
        end
    end
    -- ... (기존 activeTanks 체크)
end
```

**문제 2: 로그상 위치와 실제 위치 불일치**

- **원인**: `SetPrimaryPartCFrame()`을 `workspace.Parent` **전에** 호출하여 위치가 리셋됨
- **증거**:
  - 로그: Tank #1 (117.8, 28.0, 495.0), Tank #2 (-237.2, 20.0, 89.2) → 540 studs 떨어짐
  - 실제: VehicleSeat (135.7, 22.6, -85.3), (155.8, 22.6, -87.5) → 20 studs만 떨어짐
- **해결**: workspace 추가 **먼저**, 위치 설정 **나중에**

```lua
-- ❌ 잘못된 순서
newTank:SetPrimaryPartCFrame(CFrame.new(position))
newTank.Parent = workspace  -- 위치가 리셋됨!

-- ✅ 올바른 순서
newTank.Parent = workspace  -- 먼저 추가
activeTanks[tankId] = newTank
task.wait(0.1)  -- 모델이 로드될 때까지 대기
newTank:SetPrimaryPartCFrame(CFrame.new(position))  -- 그 다음 위치 설정
```

**문제 3: PrimaryPart 미설정**

- **원인**: 탱크 모델에 PrimaryPart가 설정되지 않으면 `SetPrimaryPartCFrame()` 실패
- **해결**: VehicleSeat를 찾아서 위치 기준으로 사용

```lua
local vehicleSeat = newTank:FindFirstChildOfClass("VehicleSeat", true)
if vehicleSeat then
    local targetCFrame = CFrame.new(position)
    if newTank.PrimaryPart then
        newTank:SetPrimaryPartCFrame(targetCFrame)
    else
        newTank:MoveTo(position)  -- Fallback
    end
end
```

#### 거리 기반 스폰

```lua
-- 첫 번째 탱크: 가까이 (30-60 studs)
-- 나머지 탱크: 멀리 (200-300 studs)
local minDistance, maxDistance
if playerSpawnIndex == 1 then
    minDistance = 30
    maxDistance = 60
else
    minDistance = 200
    maxDistance = 300
end
```

#### 스폰 위치 유효성 검사

```lua
function isValidSpawnPosition(position, minDistance, ignoreTankId)
    -- 1. 맵 경계 체크
    if math.abs(position.X) > halfMapSize or math.abs(position.Z) > halfMapSize then
        return false
    end

    -- 2. 예약된 위치 체크
    for reservedTankId, reservedPos in pairs(reservedSpawnPositions) do
        if reservedTankId ~= ignoreTankId then
            if (position - reservedPos).Magnitude < minDistance then
                return false
            end
        end
    end

    -- 3. 활성 탱크와의 거리 체크
    for tankId, tank in pairs(activeTanks) do
        if tankId ~= ignoreTankId and tank.Parent then
            local vehicleSeat = tank:FindFirstChildOfClass("VehicleSeat", true)
            if vehicleSeat then
                if (position - vehicleSeat.Position).Magnitude < minDistance then
                    return false
                end
            end
        end
    end

    return true
end
```

---

### 3. 체력 시스템 (tankHealthSystem.server.lua)

#### 핵심 메커니즘

- **탱크 체력**: 100 HP
- **포탄 데미지**: 25 (4발에 파괴)
- **쿨다운**: 같은 포탄의 중복 히트 방지 (0.5초)

#### 충돌 감지 및 필터링

**문제: 환경 오브젝트에 의한 데미지**

탱크가 Foliage(나무 잎사귀), 바위, 지형 등에 닿으면 데미지를 받아 즉시 폭발하는 문제 발생.

**해결: 환경 오브젝트 필터링 (Line 43-54)**

```lua
obj.Touched:Connect(function(otherPart)
    if not tankHealths[tank] then return end

    -- 1. 자신의 탱크 파트 제외
    if otherPart:IsDescendantOf(tank) then return end

    -- 2. 다른 탱크 파트 제외 (탱크끼리 충돌은 무시)
    if otherPart.Parent and otherPart.Parent:IsA("Model")
       and otherPart.Parent.Name:match("Havy Tank") then
        return
    end

    -- 3. 환경 오브젝트 제외 ✅ 추가된 부분
    if otherPart.Name == "Terrain" then return end
    if otherPart.Name == "Baseplate" then return end
    if otherPart.Name == "Foliage" or otherPart.Name == "Trunk" then return end
    if otherPart.Name == "Rock" then return end
    if otherPart.Parent and otherPart.Parent.Name == "Trees" then return end
    if otherPart.Parent and otherPart.Parent.Name == "Rocks" then return end
    if otherPart.Parent and otherPart.Parent.Name == "BoundaryWalls" then return end

    -- 4. 플레이어 캐릭터 제외
    if otherPart.Parent and otherPart.Parent:IsA("Model")
       and otherPart.Parent:FindFirstChildOfClass("Humanoid") then
        return
    end

    -- 5. 포탄 감지 (3가지 패턴)
    local isCannonBall = false

    -- 패턴 1: 이름에 "ball" 또는 "cannon" 포함
    if otherPart.Name:lower():match("ball") or
       otherPart.Name:lower():match("cannon") then
        isCannonBall = true
    end

    -- 패턴 2: 부모 이름 확인
    if otherPart.Parent and (otherPart.Parent.Name:lower():match("ball") or
       otherPart.Parent.Name:lower():match("cannon")) then
        isCannonBall = true
    end

    -- 패턴 3: 작은 구형 파트 (바위는 제외)
    if otherPart:IsA("Part") and otherPart.Shape == Enum.PartType.Ball
       and otherPart.Size.Magnitude < 10 then
        if not (otherPart.Name == "Rock" or
                (otherPart.Parent and otherPart.Parent.Name == "Rocks")) then
            isCannonBall = true
        end
    end

    -- 6. 포탄이면 데미지 적용
    if isCannonBall then
        -- 쿨다운 체크
        if hitCooldown[cannonBall] then return end
        hitCooldown[cannonBall] = true
        task.delay(0.5, function() hitCooldown[cannonBall] = nil end)

        -- 데미지 적용
        tankHealths[tank] = tankHealths[tank] - 25

        -- HP 0 이하 → 파괴
        if tankHealths[tank] <= 0 then
            tankHealths[tank] = nil

            -- 폭발 효과
            local explosion = Instance.new("Explosion")
            explosion.Position = tank.PrimaryPart and tank.PrimaryPart.Position
                                 or tank:GetPivot().Position
            explosion.BlastRadius = 20
            explosion.BlastPressure = 500000
            explosion.Parent = workspace

            -- 0.5초 후 탱크 제거
            task.delay(0.5, function()
                if tank and tank.Parent then
                    tank:Destroy()
                end
            end)
        end
    end
end)
```

#### 탱크 파괴 흐름

1. HP 0 도달
2. `tankHealths[tank] = nil` (체력 추적 제거)
3. 폭발 이펙트 생성 (`Explosion` 인스턴스)
4. 0.5초 후 탱크 모델 삭제
5. `tankSpawner.server.lua`의 `AncestryChanged` 이벤트 감지
6. `RESPAWN_TIME` (10초) 후 자동 리스폰

---

### 4. 자동 탑승 시스템 (autoSeatPlayers.server.lua)

#### 동작 원리

1. 플레이어 캐릭터 스폰 감지 (`CharacterAdded`)
2. 0.5초 대기 (캐릭터 완전히 로드될 때까지)
3. 50 스터드 이내의 비어있는 VehicleSeat 검색
4. 가장 가까운 탱크로 순간이동 (시트 위 3 studs)
5. 0.1초 후 착석 (`VehicleSeat:Sit()`)

#### 핵심 코드

```lua
function seatPlayerInTank(player, character)
    task.wait(0.5)  -- 캐릭터 로드 대기

    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return end

    local nearestSeat, distance = findNearestTank(humanoidRootPart.Position)

    if nearestSeat and distance < 50 then
        -- 탱크로 순간이동
        humanoidRootPart.CFrame = nearestSeat.CFrame + Vector3.new(0, 3, 0)

        task.wait(0.1)
        nearestSeat:Sit(character.Humanoid)

        print(string.format("🚜 [AutoSeat] %s을(를) 탱크에 탑승시킴", player.Name))
    end
end
```

---

## 중요 이슈 및 해결책

### ✅ 해결된 이슈

| 문제 | 원인 | 해결 | 파일 | 라인 |
|------|------|------|------|------|
| 탱크 같은 위치 스폰 | `activeTanks` 타이밍 문제 | `reservedSpawnPositions` 추가 | tankSpawner.server.lua | 32, 75-81 |
| 로그/실제 위치 불일치 | workspace 추가 전 위치 설정 | 순서 변경 (Parent → Position) | tankSpawner.server.lua | 209-232 |
| VehicleSeat 위치 오류 | PrimaryPart 미설정 | VehicleSeat 기준 계산 | tankSpawner.server.lua | 216-242 |
| 환경 오브젝트 데미지 | Foliage/Rock 충돌 감지 | 환경 오브젝트 필터링 | tankHealthSystem.server.lua | 43-54 |
| 로그 과다 출력 | 지형 생성 진행률 | 출력 간격 증가 (20→100) | generateTerrain.server.lua | 142-145 |

### ⚠️ 알려진 제약사항

1. **탱크 모델 요구사항**
   - 이름이 "Havy Tank"로 시작해야 함 (오타 주의: Heavy가 아님)
   - VehicleSeat가 반드시 포함되어야 함
   - PrimaryPart 설정 권장

2. **스폰 위치 제약**
   - 최대 시도 횟수: 150회
   - 모든 시도 실패 시 경고 메시지만 출력하고 스폰 안 됨

3. **포탄 감지 한계**
   - 이름 기반 감지: "ball", "cannon" 포함 시
   - 크기 제한: `Size.Magnitude < 10`
   - 특수한 포탄 모델은 감지 못할 수 있음

---

## 코드 컨벤션

### 명명 규칙

- **변수/함수**: camelCase (`tankHealths`, `getTerrainHeight`)
- **상수**: UPPER_SNAKE_CASE (`MAP_SIZE`, `RESPAWN_TIME`)
- **파일**: camelCase.server.lua 또는 PascalCase.lua

### 주석 스타일

```lua
--[[
    파일명.lua
    파일 설명 (한 줄)
]]

-- 섹션 코멘트
function someFunction()
    -- 인라인 코멘트
end
```

### 로그 포맷

```lua
-- 이모지 + [시스템명] + 메시지
print("✅ [TankHealth] 탱크 체력 시스템 로드 완료")
print("🎯 [TankHealth] Havy Tank 2 피격! HP: 75/100 (-25)")
print("💥 [TankHealth] Havy Tank 2 파괴됨!")
print("🔍 [TankSpawner] Tank #1 스폰 시도")
print("🚜 [AutoSeat] Player를 탱크에 탑승시킴")
```

---

## 디버깅 가이드

### Roblox Studio Output 창 활용

1. **Output 창 열기**: View > Output (또는 `Ctrl+Alt+M`)
2. **Console 열기**: F9 (전체 로그 확인)
3. **로그 필터링**: Output 창에서 검색 기능 사용

### 주요 로그 검색 키워드

- `[TankSpawner]` - 탱크 스폰 관련
- `[TankHealth]` - 체력/데미지 관련
- `[AutoSeat]` - 자동 탑승 관련
- `피격` - 탱크가 데미지 받은 경우
- `파괴` - 탱크 파괴 이벤트
- `VehicleSeat` - VehicleSeat 위치 디버깅

### 일반적인 문제 해결

**문제: 탱크가 스폰되지 않음**
- Output에서 `[TankSpawner]` 검색
- "스폰 위치를 찾을 수 없음" 메시지 확인
- Config.lua의 `MIN_SPAWN_DISTANCE` 값 조정
- 탱크 템플릿 존재 여부 확인

**문제: 탱크가 즉시 파괴됨**
- Output에서 `피격` 검색
- 어떤 오브젝트와 충돌했는지 확인
- `tankHealthSystem.server.lua`의 필터링 로직 확인

**문제: 플레이어가 탱크에 탑승 안 됨**
- Output에서 `[AutoSeat]` 검색
- "가까운 탱크 없음" 또는 "사용 가능한 탱크 없음" 확인
- 50 스터드 이내에 탱크가 있는지 확인

**문제: 지형이 생성되지 않음**
- Output에서 `지형 생성` 검색
- `Config` 또는 `PropFactory` 모듈 로드 실패 확인
- ReplicatedStorage에 모듈이 있는지 확인

---

## Config.lua 설정 가이드

### 맵 크기 조정

```lua
Config.MAP_SIZE = 1200              -- 전체 맵 크기 (스터드)
Config.MAP_HEIGHT = 80              -- 최대 지형 높이
Config.CENTER_FLAT_RADIUS = 200     -- 중앙 평지 반경
```

**주의**: `MAP_SIZE`를 늘리면 지형 생성 시간이 크게 증가합니다.
- 1200×1200: ~30초
- 2400×2400: ~2-3분

### 지형 생성 파라미터

```lua
Config.TERRAIN = {
    NOISE_SCALE = 0.02,       -- 작을수록 완만 (0.01~0.05 권장)
    NOISE_AMPLITUDE = 25,     -- 높이 변화폭 (10~50 권장)
    BASE_HEIGHT = 20,         -- 기본 지면 높이
    CENTER_HEIGHT = 15,       -- 중앙 평지 높이
    CENTER_SMOOTHING = 30,    -- 평지 전환 부드러움
    VOXEL_SIZE = 4,           -- 복셀 크기 (4 권장, 작을수록 느림)
}
```

### 프롭 밀도

```lua
Config.PROPS = {
    TREE_COUNT = 160,                       -- 나무 개수
    ROCK_COUNT = 120,                       -- 바위 개수
    MIN_DISTANCE_FROM_CENTER = 150,         -- 중앙 제외 반경
    MIN_PROP_SPACING = 20,                  -- 프롭 간 최소 간격
}
```

### 탱크 스폰

```lua
Config.TANK = {
    RESPAWN_TIME = 10,                      -- 리스폰 대기 시간 (초)
    MIN_SPAWN_DISTANCE = 250,               -- 탱크 간 최소 거리
    SPAWN_HEIGHT_OFFSET = 2,                -- 지면에서 떠있는 높이
    MAX_SPAWN_ATTEMPTS = 150,               -- 최대 스폰 시도 횟수
    WRECKAGE_CLEANUP_TIME = 10,             -- 잔해 제거 시간
}
```

---

## 성능 최적화

### 지형 생성 최적화

1. **VOXEL_SIZE 증가**: 4 → 8 (정밀도 감소, 속도 2배 증가)
2. **MAP_SIZE 감소**: 1200 → 800 (생성 시간 1/2)
3. **진행률 출력 간격**: 더 늘리기 (100 → 200)

### 탱크 스폰 최적화

1. **MAX_SPAWN_ATTEMPTS 감소**: 150 → 100
2. **MIN_SPAWN_DISTANCE 감소**: 250 → 150 (더 가까운 배치 허용)

### 충돌 감지 최적화

1. **hitCooldown**: 중복 히트 방지로 이벤트 수 감소
2. **조기 리턴**: 필터링 로직을 빠른 체크부터 순서대로 배치

---

## 추가 개발 아이디어

### 단기 (쉬움)

- [ ] 탱크 파괴 시 킬/데스 스코어보드
- [ ] 리스폰 카운트다운 UI
- [ ] 탱크 HP 바 표시

### 중기 (보통)

- [ ] 여러 종류의 탱크 (속도형, 방어형, 공격형)
- [ ] 파워업 아이템 (체력 회복, 데미지 증가)
- [ ] 미니맵 표시

### 장기 (어려움)

- [ ] 팀 모드 (2팀 대전)
- [ ] 랭크 시스템 및 레벨업
- [ ] 커스텀 탱크 스킨

---

## 관련 문서

- [README.md](README.md) - 프로젝트 소개
- [CHANGELOG.md](CHANGELOG.md) - 개발 변경 로그
- [STUDIO_SETUP_GUIDE.txt](STUDIO_SETUP_GUIDE.txt) - Studio 전용 설정

---

**마지막 업데이트**: 2025-10-25
**작성자**: Claude (AI Assistant) & Developer
