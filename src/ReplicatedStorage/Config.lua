--[[
	Config.lua
	맵 생성 및 게임플레이 설정값 관리
]]

local Config = {}

-- 맵 크기 설정 (1200×1200 스터드 - 탱크 전투 적정)
Config.MAP_SIZE = 1200  -- 맵 한 변의 길이 (스터드)
Config.MAP_HEIGHT = 80  -- 최대 지형 높이

-- 중앙 평지 영역
Config.CENTER_FLAT_RADIUS = 200  -- 중앙 400×400 평지 반경

-- 지형 생성 설정
Config.TERRAIN = {
	-- Perlin 노이즈 설정 (지형 고도)
	NOISE_SCALE = 0.02,  -- 노이즈 스케일 (작을수록 완만)
	NOISE_AMPLITUDE = 25,  -- 높이 변화폭
	BASE_HEIGHT = 20,  -- 기본 지면 높이

	-- 중앙 평지 설정
	CENTER_HEIGHT = 15,  -- 중앙 평지 높이
	CENTER_SMOOTHING = 30,  -- 평지 전환 부드러움

	-- 지형 재질 설정
	GROUND_MATERIAL = Enum.Material.Ground,  -- 흙
	MUD_MATERIAL = Enum.Material.Mud,  -- 진흙

	-- 습도 노이즈 (진흙/흙 분포)
	HUMIDITY_SCALE = 0.05,
	MUD_THRESHOLD = 0.3,  -- 이 값 이상이면 진흙

	-- 지형 생성 해상도
	VOXEL_SIZE = 4,  -- 복셀 크기 (작을수록 정밀하지만 느림)
}

-- 프롭(나무, 바위) 설정
Config.PROPS = {
	-- 나무 설정
	TREE_COUNT = 160,  -- 나무 개수 (4배 확대)
	TREE_MIN_SCALE = 0.8,
	TREE_MAX_SCALE = 1.5,

	-- 바위 설정
	ROCK_COUNT = 120,  -- 바위 개수 (4배 확대)
	ROCK_MIN_SCALE = 0.6,
	ROCK_MAX_SCALE = 2.0,

	-- 프롭 배치 설정
	MIN_DISTANCE_FROM_CENTER = 150,  -- 중앙에서 최소 거리 (확대)
	MIN_PROP_SPACING = 20,  -- 프롭 간 최소 간격 (확대)
	MAX_PLACEMENT_ATTEMPTS = 100,  -- 배치 시도 횟수
}

-- 경계 벽 설정
Config.BOUNDARY = {
	HEIGHT = 50,  -- 벽 높이
	THICKNESS = 2,  -- 벽 두께
	TRANSPARENCY = 0.95,  -- 투명도 (0.95 = 거의 투명)
	MATERIAL = Enum.Material.ForceField,
	COLOR = Color3.fromRGB(100, 150, 255),
}

-- 탱크 스폰 설정
Config.TANK = {
	RESPAWN_TIME = 10,  -- 파괴 후 리스폰 시간 (초)
	MIN_SPAWN_DISTANCE = 250,  -- 다른 탱크와 최소 거리 (250 스터드)
	SPAWN_HEIGHT_OFFSET = 2,  -- 지면에서 떠있는 높이
	MAX_SPAWN_ATTEMPTS = 150,  -- 스폰 위치 찾기 최대 시도 (증가)
	WRECKAGE_CLEANUP_TIME = 10,  -- 잔해 치우는 시간 (초)
}

return Config
