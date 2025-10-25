--[[
	generateTerrain.server.lua
	서버 시작 시 지형 자동 생성
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local terrain = workspace.Terrain

-- Perlin 노이즈 함수 (간단한 구현)
local function perlinNoise(x, z, scale)
	-- math.noise는 Roblox에 없으므로 sin/cos 조합으로 유사 노이즈 생성
	local noise = math.sin(x * scale) * math.cos(z * scale) * 0.5
		+ math.sin(x * scale * 2 + z * scale) * 0.25
		+ math.cos(z * scale * 2 - x * scale * 0.5) * 0.25
	return noise
end

-- 중앙으로부터의 거리에 따른 평지 블렌딩
local function getCenterBlendFactor(x, z)
	local distance = math.sqrt(x * x + z * z)
	if distance < Config.CENTER_FLAT_RADIUS then
		-- 중앙 평지 영역
		return 1
	elseif distance < Config.CENTER_FLAT_RADIUS + Config.TERRAIN.CENTER_SMOOTHING then
		-- 전환 영역 (부드럽게 블렌드)
		local blend = 1 - (distance - Config.CENTER_FLAT_RADIUS) / Config.TERRAIN.CENTER_SMOOTHING
		return blend
	else
		-- 외곽 지역
		return 0
	end
end

-- 습도 노이즈 (진흙/흙 결정)
local function getHumidity(x, z)
	return perlinNoise(x, z, Config.TERRAIN.HUMIDITY_SCALE)
end

-- 지형 높이 계산
local function getTerrainHeight(x, z)
	local blendFactor = getCenterBlendFactor(x, z)

	-- 노이즈 기반 높이
	local noiseHeight = Config.TERRAIN.BASE_HEIGHT
		+ perlinNoise(x, z, Config.TERRAIN.NOISE_SCALE) * Config.TERRAIN.NOISE_AMPLITUDE

	-- 중앙 평지 높이
	local centerHeight = Config.TERRAIN.CENTER_HEIGHT

	-- 블렌드
	return centerHeight * blendFactor + noiseHeight * (1 - blendFactor)
end

-- 지형 재질 결정
local function getTerrainMaterial(x, z, height)
	local humidity = getHumidity(x, z)

	if humidity > Config.TERRAIN.MUD_THRESHOLD then
		return Config.TERRAIN.MUD_MATERIAL
	else
		return Config.TERRAIN.GROUND_MATERIAL
	end
end

-- 경계 벽 생성
local function createBoundaryWalls()
	local halfSize = Config.MAP_SIZE / 2
	local height = Config.BOUNDARY.HEIGHT
	local thickness = Config.BOUNDARY.THICKNESS

	local wallFolder = Instance.new("Folder")
	wallFolder.Name = "BoundaryWalls"
	wallFolder.Parent = workspace

	-- 4개의 벽 생성 (북, 남, 동, 서)
	local walls = {
		{name = "NorthWall", size = Vector3.new(Config.MAP_SIZE, height, thickness), position = Vector3.new(0, height/2, halfSize)},
		{name = "SouthWall", size = Vector3.new(Config.MAP_SIZE, height, thickness), position = Vector3.new(0, height/2, -halfSize)},
		{name = "EastWall", size = Vector3.new(thickness, height, Config.MAP_SIZE), position = Vector3.new(halfSize, height/2, 0)},
		{name = "WestWall", size = Vector3.new(thickness, height, Config.MAP_SIZE), position = Vector3.new(-halfSize, height/2, 0)},
	}

	for _, wallData in ipairs(walls) do
		local wall = Instance.new("Part")
		wall.Name = wallData.name
		wall.Size = wallData.size
		wall.Position = wallData.position
		wall.Anchored = true
		wall.CanCollide = true
		wall.Transparency = Config.BOUNDARY.TRANSPARENCY
		wall.Material = Config.BOUNDARY.MATERIAL
		wall.Color = Config.BOUNDARY.COLOR
		wall.TopSurface = Enum.SurfaceType.Smooth
		wall.BottomSurface = Enum.SurfaceType.Smooth
		wall.Parent = wallFolder
	end

	print("경계 벽 생성 완료")
end

-- 지형 생성 메인 함수
local function generateTerrain()
	print("=== 지형 생성 시작 ===")

	-- 기존 지형 제거
	terrain:Clear()
	print("기존 지형 제거 완료")

	local halfSize = Config.MAP_SIZE / 2
	local voxelSize = Config.TERRAIN.VOXEL_SIZE

	local startTime = tick()
	local voxelCount = 0

	-- 지형 복셀 생성
	for x = -halfSize, halfSize, voxelSize do
		for z = -halfSize, halfSize, voxelSize do
			-- 해당 위치의 높이 계산
			local height = getTerrainHeight(x, z)

			-- 지면부터 높이까지 복셀 채우기
			for y = 0, height, voxelSize do
				local material = getTerrainMaterial(x, z, y)

				-- 복셀 블록 생성
				local position = Vector3.new(x, y, z)
				local size = Vector3.new(voxelSize, voxelSize, voxelSize)

				terrain:FillBlock(
					CFrame.new(position),
					size,
					material
				)

				voxelCount = voxelCount + 1
			end
		end

		-- 진행상황 출력 (매 100스터드마다만)
		if x % 100 == 0 then
			local progress = (x + halfSize) / Config.MAP_SIZE * 100
			print(string.format("지형 생성: %.0f%%", progress))
		end
	end

	local elapsed = tick() - startTime
	print(string.format("지형 생성 완료 - %d 복셀, %.2f초 소요", voxelCount, elapsed))

	-- 경계 벽 생성
	createBoundaryWalls()

	print("=== 지형 생성 완료 ===")
end

-- 스크립트 실행
print("지형 생성 스크립트 로드됨")
wait(1)  -- 다른 서비스 초기화 대기
generateTerrain()
