# BattleTankFFA 개발 로그

## 2025-10-25

### 탱크 스폰 위치 시스템 수정

**문제:**
- 탱크들이 같은 위치에 스폰되는 문제
- 로그상으로는 멀리 떨어진 위치를 계산했으나 실제로는 같은 곳에 배치됨
- SetPrimaryPartCFrame이 workspace.Parent 전에 호출되어 위치가 리셋됨

**해결:**
1. `reservedSpawnPositions` 딕셔너리 추가 - 스폰 위치를 미리 예약하여 중복 방지
2. workspace 추가 순서 변경 - `newTank.Parent = workspace`를 **먼저** 실행한 후 위치 설정
3. VehicleSeat 기반 위치 계산으로 변경 - PrimaryPart 대신 VehicleSeat 사용
4. 거리 기반 스폰 구현:
   - 첫 번째 탱크: 플레이어 근처 30-60 스터드
   - 나머지 탱크: 200-300 스터드 떨어진 곳

**수정 파일:**
- `src/ServerScriptService/tankSpawner.server.lua`

**결과:**
- 탱크가 531.2 스터드 떨어져서 정상 스폰 확인
- 첫 번째 탱크는 플레이어 근처에 배치되어 쉽게 접근 가능

### 환경 오브젝트 충돌 데미지 수정

**문제:**
- 탱크가 Foliage(나무 잎사귀), 바위, 지형 등 환경 오브젝트에 닿으면 데미지를 받음
- 탱크가 스폰 직후 주변 나무에 닿아서 즉시 폭발

**로그 예시:**
```
🎯 [TankHealth] Havy Tank 2 피격! HP: 75/100 (-25) [충돌: Foliage]
🎯 [TankHealth] Havy Tank 2 피격! HP: 50/100 (-25) [충돌: Foliage]
🎯 [TankHealth] Havy Tank 2 피격! HP: 25/100 (-25) [충돌: Foliage]
🎯 [TankHealth] Havy Tank 2 피격! HP: 0/100 (-25) [충돌: Foliage]
💥 [TankHealth] Havy Tank 2 파괴됨! (HP: 0)
```

**해결:**
환경 오브젝트 필터링 추가 (43-54번째 줄):
- Terrain (지형 복셀)
- Baseplate (기본 바닥)
- Foliage, Trunk (나무 부품)
- Rock (바위)
- Trees/Rocks 폴더 내의 모든 파트
- BoundaryWalls (경계 벽)
- 플레이어 캐릭터 (Humanoid가 있는 모델)

**수정 파일:**
- `src/ServerScriptService/tankHealthSystem.server.lua`

**결과:**
- 탱크가 환경 오브젝트와 충돌해도 데미지를 받지 않음
- 오직 포탄에만 데미지를 받음

### 로그 출력 최적화

**문제:**
- 지형 생성 로그가 너무 많아서 중요한 탱크 스폰 로그를 찾기 어려움

**해결:**
- 지형 생성 진행상황 출력 간격을 20 스터드 → 100 스터드로 변경

**수정 파일:**
- `src/ServerScriptService/generateTerrain.server.lua` (142-145번째 줄)

---

## 현재 시스템 구조

### 주요 스크립트

1. **generateTerrain.server.lua** - 서버 시작 시 지형 자동 생성
   - Perlin 노이즈 기반 지형 생성
   - 중앙 평지 영역 (400×400)
   - 경계 벽 생성

2. **tankSpawner.server.lua** - 탱크 스폰 및 리스폰 관리
   - 플레이어당 N개 탱크 스폰
   - VehicleSeat 기반 위치 계산
   - 거리 기반 스폰 (첫 탱크 가까이, 나머지 멀리)
   - 파괴 후 자동 리스폰

3. **tankHealthSystem.server.lua** - 탱크 체력 및 데미지 시스템
   - 탱크당 HP 100
   - 포탄 1발당 25 데미지
   - 환경 오브젝트 필터링
   - 파괴 시 폭발 효과

4. **autoSeatPlayers.server.lua** - 플레이어 자동 탑승
   - 플레이어 스폰 시 가까운 탱크에 자동 탑승
   - 50 스터드 이내 탱크 검색

### 설정 파일

- **Config.lua** - 게임 전반 설정값
  - 맵 크기: 1200×1200 스터드
  - 중앙 평지: 반경 200 스터드
  - 탱크 스폰 거리: 250 스터드 (기본값)
  - 리스폰 시간: 10초

---

## 다음 작업 예정

- [ ] 포탄 발사 시스템 테스트
- [ ] 탱크 간 전투 밸런스 조정
- [ ] 맵 크기/밀도 조정
