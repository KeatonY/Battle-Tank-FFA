# Battle Tank FFA

Roblox 탱크 전투 FFA (Free For All) 게임

![Battle Tank FFA](BattleTankFFA.png)

## 📋 프로젝트 개요

플레이어가 탱크를 조종하여 자유롭게 전투하는 Roblox 멀티플레이어 게임입니다.
절차적 생성(Procedural Generation)을 통해 매번 다른 지형과 환경에서 전투를 즐길 수 있습니다.

## 🎮 게임 특징

- **절차적 지형 생성**: Perlin 노이즈 기반 자연스러운 지형
- **중앙 평지 전투 지역**: 400×400 스터드 크기의 주 전투 공간
- **자동 탱크 스폰**: 플레이어당 여러 대의 탱크 자동 배치
- **체력 시스템**: 탱크 HP 100, 포탄당 25 데미지
- **자동 리스폰**: 파괴된 탱크는 10초 후 자동 재생성
- **자동 탑승**: 플레이어 스폰 시 가까운 탱크에 자동 탑승

## 🗺️ 맵 사양

- **맵 크기**: 1200×1200 스터드
- **중앙 평지**: 반경 200 스터드 (400×400)
- **최대 지형 높이**: 80 스터드
- **나무**: 160개 (절차적 배치)
- **바위**: 120개 (절차적 배치)
- **경계 벽**: 반투명 ForceField 재질

## 🛠️ 기술 스택

- **Roblox Studio**: 게임 개발 환경
- **Luau**: Roblox 스크립팅 언어
- **Rojo**: 로컬 파일 시스템 동기화 도구
- **Git**: 버전 관리

## 📁 프로젝트 구조

```
BattleTankFFA/
├── src/
│   ├── ReplicatedStorage/
│   │   ├── Config.lua              # 게임 설정값
│   │   ├── PropFactory.lua         # 나무/바위 생성 팩토리
│   │   └── utils.lua
│   ├── ServerScriptService/
│   │   ├── generateTerrain.server.lua    # 지형 생성
│   │   ├── tankSpawner.server.lua        # 탱크 스폰 시스템
│   │   ├── tankHealthSystem.server.lua   # 체력 및 데미지
│   │   ├── autoSeatPlayers.server.lua    # 자동 탑승
│   │   ├── propScatter.server.lua        # 프롭 배치
│   │   └── ...
│   └── StarterPlayer/
│       └── StarterPlayerScripts/
│           └── init.client.lua
├── default.project.json          # Rojo 프로젝트 설정
├── Battle Tank FFA.rbxl          # Roblox 게임 파일
├── CHANGELOG.md                  # 개발 변경 로그
├── README.md                     # 프로젝트 소개 (이 파일)
└── CLAUDE.md                     # 개발자 참고 문서
```

## 🚀 시작하기

### 필수 요구사항

- [Roblox Studio](https://www.roblox.com/create)
- [Rojo](https://rojo.space/) (선택사항 - 로컬 개발용)

### Rojo를 사용한 로컬 개발

1. **저장소 클론**
   ```bash
   git clone <repository-url>
   cd BattleTankFFA
   ```

2. **Rojo 서버 시작**
   ```bash
   rojo serve
   ```

3. **Roblox Studio에서 연결**
   - Roblox Studio 열기
   - Rojo 플러그인에서 "Connect" 클릭
   - `localhost:34872` 연결

4. **플레이 테스트**
   - Studio에서 "Play" 버튼 클릭
   - 또는 F5 키 누르기

### Rojo 없이 Studio에서만 개발

자세한 내용은 [STUDIO_SETUP_GUIDE.txt](STUDIO_SETUP_GUIDE.txt)를 참조하세요.

## 🎯 핵심 시스템

### 1. 지형 생성 (generateTerrain.server.lua)

- Perlin 노이즈 알고리즘으로 자연스러운 높낮이 생성
- 중앙에서 멀어질수록 지형 기복이 심해짐
- 습도 노이즈로 진흙/흙 재질 분포 결정

### 2. 탱크 스폰 (tankSpawner.server.lua)

- VehicleSeat 기반 정확한 위치 계산
- 거리 기반 스폰:
  - 첫 번째 탱크: 플레이어 근처 30-60 스터드
  - 나머지 탱크: 200-300 스터드 떨어진 곳
- 충돌 방지를 위한 예약 시스템

### 3. 체력 시스템 (tankHealthSystem.server.lua)

- 탱크당 HP 100
- 포탄 1발당 25 데미지 (4발에 파괴)
- 환경 오브젝트(나무, 바위, 지형) 충돌 필터링
- 파괴 시 폭발 이펙트 및 자동 리스폰

### 4. 자동 탑승 (autoSeatPlayers.server.lua)

- 플레이어 스폰 시 50 스터드 이내 탱크 검색
- 가장 가까운 비어있는 탱크에 자동 탑승
- 탱크로 순간이동 후 착석

## ⚙️ 설정 파일 (Config.lua)

주요 설정값을 수정하여 게임플레이를 조정할 수 있습니다:

```lua
Config.MAP_SIZE = 1200              -- 맵 크기
Config.CENTER_FLAT_RADIUS = 200     -- 중앙 평지 반경
Config.TANK.RESPAWN_TIME = 10       -- 리스폰 시간 (초)
Config.PROPS.TREE_COUNT = 160       -- 나무 개수
Config.PROPS.ROCK_COUNT = 120       -- 바위 개수
```

## 📝 개발 로그

개발 중 발생한 이슈와 해결 방법은 [CHANGELOG.md](CHANGELOG.md)를 참조하세요.

## 🤝 기여 가이드

1. Feature 브랜치 생성 (`git checkout -b feature/AmazingFeature`)
2. 변경사항 커밋 (`git commit -m 'Add some AmazingFeature'`)
3. 브랜치 푸시 (`git push origin feature/AmazingFeature`)
4. Pull Request 생성

## 📄 라이센스

이 프로젝트는 개인 학습 및 개발 목적으로 제작되었습니다.

## 🔗 관련 링크

- [Roblox Developer Hub](https://create.roblox.com/docs)
- [Rojo Documentation](https://rojo.space/docs/)
- [Luau Language Reference](https://luau-lang.org/)

---

**개발자 노트**: 더 자세한 기술 문서는 [CLAUDE.md](CLAUDE.md)를 참조하세요.
