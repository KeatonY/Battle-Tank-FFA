--[[
	GenerateMapPlugin.server.lua
	편집 모드에서도 맵을 생성할 수 있는 Plugin

	사용법:
	1. Roblox Studio에서 Plugins 탭에 "Generate Map" 버튼이 생성됩니다
	2. 버튼을 클릭하면 편집 모드에서 즉시 지형과 프롭이 생성됩니다
]]

-- Plugin인지 확인 (Studio 편집 모드에서만 실행)
if not plugin then
	warn("이 스크립트는 Plugin으로 실행되어야 합니다")
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

-- Config와 PropFactory 모듈 로드 대기
local Config = ReplicatedStorage:FindFirstChild("Config")
local PropFactory = ReplicatedStorage:FindFirstChild("PropFactory")

if not Config or not PropFactory then
	warn("Config.lua 또는 PropFactory.lua를 찾을 수 없습니다!")
	return
end

Config = require(Config)
PropFactory = require(PropFactory)

-- Toolbar 및 버튼 생성
local toolbar = plugin:CreateToolbar("BattleTank Map Generator")
local button = toolbar:CreateButton(
	"Generate Map",
	"클릭하여 전체 맵 생성 (지형 + 프롭)",
	"rbxasset://textures/ui/GuiImagePlaceholder.png"
)

-- Perlin 노이즈 함수
local function perlinNoise(x, z, scale)
	local noise = math.sin(x * scale) * math.cos(z * scale) * 0.5
		+ math.sin(x * scale * 2 + z * scale) * 0.25
		+ math.cos(z * scale * 2 - x * scale * 0.5) * 0.25
	return noise
end

local function getCenterBlendFactor(x, z)
	local distance = math.sqrt(x * x + z * z)
	if distance < Config.CENTER_FLAT_RADIUS then
		return 1
	elseif distance < Config.CENTER_FLAT_RADIUS + Config.TERRAIN.CENTER_SMOOTHING then
		local blend = 1 - (distance - Config.CENTER_FLAT_RADIUS) / Config.TERRAIN.CENTER_SMOOTHING
		return blend
	else
		return 0
	end
end

local function getHumidity(x, z)
	return perlinNoise(x, z, Config.TERRAIN.HUMIDITY_SCALE)
end

local function getTerrainHeight(x, z)
	local blendFactor = getCenterBlendFactor(x, z)
	local noiseHeight = Config.TERRAIN.BASE_HEIGHT
		+ perlinNoise(x, z, Config.TERRAIN.NOISE_SCALE) * Config.TERRAIN.NOISE_AMPLITUDE
	local centerHeight = Config.TERRAIN.CENTER_HEIGHT
	return centerHeight * blendFactor + noiseHeight * (1 - blendFactor)
end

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

	-- 기존 벽 제거
	local existingWalls = workspace:FindFirstChild("BoundaryWalls")
	if existingWalls then
		existingWalls:Destroy()
	end

	local wallFolder = Instance.new("Folder")
	wallFolder.Name = "BoundaryWalls"
	wallFolder.Parent = workspace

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

	print("[Plugin] 경계 벽 생성 완료")
end

-- 지형 생성
local function generateTerrain()
	print("[Plugin] === 지형 생성 시작 ===")

	local terrain = workspace.Terrain
	terrain:Clear()
	print("[Plugin] 기존 지형 제거 완료")

	local halfSize = Config.MAP_SIZE / 2
	local voxelSize = Config.TERRAIN.VOXEL_SIZE

	local startTime = tick()
	local voxelCount = 0

	for x = -halfSize, halfSize, voxelSize do
		for z = -halfSize, halfSize, voxelSize do
			local height = getTerrainHeight(x, z)

			for y = 0, height, voxelSize do
				local material = getTerrainMaterial(x, z, y)
				local position = Vector3.new(x, y, z)
				local size = Vector3.new(voxelSize, voxelSize, voxelSize)

				terrain:FillBlock(CFrame.new(position), size, material)
				voxelCount = voxelCount + 1
			end
		end

		if x % 20 == 0 then
			local progress = (x + halfSize) / Config.MAP_SIZE * 100
			print(string.format("[Plugin] 지형 생성 진행: %.1f%%", progress))
		end
	end

	local elapsed = tick() - startTime
	print(string.format("[Plugin] 지형 생성 완료 - %d 복셀, %.2f초 소요", voxelCount, elapsed))

	createBoundaryWalls()
end

-- 프롭 배치
local function scatterProps()
	print("[Plugin] === 프롭 배치 시작 ===")

	local random = Random.new()
	local placedPositions = {}

	local function getDistance(pos1, pos2)
		local dx = pos1.X - pos2.X
		local dz = pos1.Z - pos2.Z
		return math.sqrt(dx * dx + dz * dz)
	end

	local function isValidPosition(position)
		local distanceFromCenter = math.sqrt(position.X * position.X + position.Z * position.Z)
		if distanceFromCenter < Config.PROPS.MIN_DISTANCE_FROM_CENTER then
			return false
		end

		for _, placedPos in ipairs(placedPositions) do
			if getDistance(position, placedPos) < Config.PROPS.MIN_PROP_SPACING then
				return false
			end
		end

		return true
	end

	local function getRandomPosition()
		local halfSize = Config.MAP_SIZE / 2
		return Vector3.new(
			random:NextNumber(-halfSize + 10, halfSize - 10),
			0,
			random:NextNumber(-halfSize + 10, halfSize - 10)
		)
	end

	-- 기존 프롭 제거
	local existingTrees = workspace:FindFirstChild("Trees")
	if existingTrees then existingTrees:Destroy() end
	local existingRocks = workspace:FindFirstChild("Rocks")
	if existingRocks then existingRocks:Destroy() end

	-- 나무 배치
	local treeFolder = Instance.new("Folder")
	treeFolder.Name = "Trees"
	treeFolder.Parent = workspace

	local treesPlaced = 0
	local attempts = 0
	local maxAttempts = Config.PROPS.MAX_PLACEMENT_ATTEMPTS

	while treesPlaced < Config.PROPS.TREE_COUNT and attempts < maxAttempts * Config.PROPS.TREE_COUNT do
		attempts = attempts + 1
		local position = getRandomPosition()

		if isValidPosition(position) then
			local scale = random:NextNumber(Config.PROPS.TREE_MIN_SCALE, Config.PROPS.TREE_MAX_SCALE)
			local tree = PropFactory.CreateTree(scale)

			if PropFactory.PlacePropOnTerrain(tree, position) then
				tree.Parent = treeFolder
				table.insert(placedPositions, Vector3.new(position.X, 0, position.Z))
				treesPlaced = treesPlaced + 1
			else
				tree:Destroy()
			end
		end
	end

	print(string.format("[Plugin] 나무 배치 완료: %d개", treesPlaced))

	-- 바위 배치
	local rockFolder = Instance.new("Folder")
	rockFolder.Name = "Rocks"
	rockFolder.Parent = workspace

	local rocksPlaced = 0
	attempts = 0

	while rocksPlaced < Config.PROPS.ROCK_COUNT and attempts < maxAttempts * Config.PROPS.ROCK_COUNT do
		attempts = attempts + 1
		local position = getRandomPosition()

		if isValidPosition(position) then
			local scale = random:NextNumber(Config.PROPS.ROCK_MIN_SCALE, Config.PROPS.ROCK_MAX_SCALE)
			local rock = PropFactory.CreateRock(scale)

			if PropFactory.PlacePropOnTerrain(rock, position) then
				rock.Parent = rockFolder
				table.insert(placedPositions, Vector3.new(position.X, 0, position.Z))
				rocksPlaced = rocksPlaced + 1
			else
				rock:Destroy()
			end
		end
	end

	print(string.format("[Plugin] 바위 배치 완료: %d개", rocksPlaced))
	print(string.format("[Plugin] === 프롭 배치 완료 (총 %d개) ===", #placedPositions))
end

-- 버튼 클릭 이벤트
button.Click:Connect(function()
	print("\n[Plugin] ========================================")
	print("[Plugin] 맵 생성 시작!")
	print("[Plugin] ========================================\n")

	-- Undo 기록 시작
	ChangeHistoryService:SetWaypoint("맵 생성 시작")

	-- 지형 생성
	local success, err = pcall(generateTerrain)
	if not success then
		warn("[Plugin] 지형 생성 실패:", err)
		return
	end

	-- 프롭 배치
	success, err = pcall(scatterProps)
	if not success then
		warn("[Plugin] 프롭 배치 실패:", err)
		return
	end

	-- Undo 기록 종료
	ChangeHistoryService:SetWaypoint("맵 생성 완료")

	print("\n[Plugin] ========================================")
	print("[Plugin] 맵 생성 완료! 편집 화면에서 확인하세요.")
	print("[Plugin] ========================================\n")
end)

print("[Plugin] BattleTank Map Generator 로드 완료")
print("[Plugin] Plugins 탭에서 'Generate Map' 버튼을 클릭하세요!")
