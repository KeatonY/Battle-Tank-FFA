--[[
	GenerateMapCommand.lua

	편집 모드에서 맵을 생성하는 Command Bar 스크립트

	사용법:
	1. Roblox Studio에서 View > Command Bar 열기
	2. 이 파일의 내용을 Command Bar에 복사 & 붙여넣기
	3. Enter 키로 실행

	또는:
	1. 이 스크립트를 Workspace에 Script로 추가
	2. 스크립트를 마우스 우클릭 > "Run" 선택
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Config와 PropFactory 확인
local Config = ReplicatedStorage:FindFirstChild("Config")
local PropFactory = ReplicatedStorage:FindFirstChild("PropFactory")

if not Config or not PropFactory then
	error("Config.lua 또는 PropFactory.lua를 찾을 수 없습니다! ReplicatedStorage에 파일이 있는지 확인하세요.")
end

Config = require(Config)
PropFactory = require(PropFactory)

print("=== 맵 생성 시작 ===")

-- 노이즈 함수들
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
		return 1 - (distance - Config.CENTER_FLAT_RADIUS) / Config.TERRAIN.CENTER_SMOOTHING
	else
		return 0
	end
end

local function getHumidity(x, z)
	return perlinNoise(x, z, Config.TERRAIN.HUMIDITY_SCALE)
end

local function getTerrainHeight(x, z)
	local blendFactor = getCenterBlendFactor(x, z)
	local noiseHeight = Config.TERRAIN.BASE_HEIGHT + perlinNoise(x, z, Config.TERRAIN.NOISE_SCALE) * Config.TERRAIN.NOISE_AMPLITUDE
	local centerHeight = Config.TERRAIN.CENTER_HEIGHT
	return centerHeight * blendFactor + noiseHeight * (1 - blendFactor)
end

local function getTerrainMaterial(x, z)
	local humidity = getHumidity(x, z)
	return humidity > Config.TERRAIN.MUD_THRESHOLD and Config.TERRAIN.MUD_MATERIAL or Config.TERRAIN.GROUND_MATERIAL
end

-- 1. 지형 생성
print("1. 지형 생성 중...")
local terrain = workspace.Terrain
terrain:Clear()

local halfSize = Config.MAP_SIZE / 2
local voxelSize = Config.TERRAIN.VOXEL_SIZE

for x = -halfSize, halfSize, voxelSize do
	for z = -halfSize, halfSize, voxelSize do
		local height = getTerrainHeight(x, z)
		for y = 0, height, voxelSize do
			terrain:FillBlock(
				CFrame.new(x, y, z),
				Vector3.new(voxelSize, voxelSize, voxelSize),
				getTerrainMaterial(x, z)
			)
		end
	end
	if x % 40 == 0 then
		print(string.format("  진행: %.0f%%", (x + halfSize) / Config.MAP_SIZE * 100))
	end
end
print("  지형 생성 완료!")

-- 2. 경계 벽 생성
print("2. 경계 벽 생성 중...")
local existingWalls = workspace:FindFirstChild("BoundaryWalls")
if existingWalls then existingWalls:Destroy() end

local wallFolder = Instance.new("Folder")
wallFolder.Name = "BoundaryWalls"
wallFolder.Parent = workspace

local walls = {
	{name = "NorthWall", size = Vector3.new(Config.MAP_SIZE, Config.BOUNDARY.HEIGHT, Config.BOUNDARY.THICKNESS), position = Vector3.new(0, Config.BOUNDARY.HEIGHT/2, halfSize)},
	{name = "SouthWall", size = Vector3.new(Config.MAP_SIZE, Config.BOUNDARY.HEIGHT, Config.BOUNDARY.THICKNESS), position = Vector3.new(0, Config.BOUNDARY.HEIGHT/2, -halfSize)},
	{name = "EastWall", size = Vector3.new(Config.BOUNDARY.THICKNESS, Config.BOUNDARY.HEIGHT, Config.MAP_SIZE), position = Vector3.new(halfSize, Config.BOUNDARY.HEIGHT/2, 0)},
	{name = "WestWall", size = Vector3.new(Config.BOUNDARY.THICKNESS, Config.BOUNDARY.HEIGHT, Config.MAP_SIZE), position = Vector3.new(-halfSize, Config.BOUNDARY.HEIGHT/2, 0)},
}

for _, w in ipairs(walls) do
	local wall = Instance.new("Part")
	wall.Name = w.name
	wall.Size = w.size
	wall.Position = w.position
	wall.Anchored = true
	wall.CanCollide = true
	wall.Transparency = Config.BOUNDARY.TRANSPARENCY
	wall.Material = Config.BOUNDARY.MATERIAL
	wall.Color = Config.BOUNDARY.COLOR
	wall.Parent = wallFolder
end
print("  경계 벽 생성 완료!")

-- 3. 프롭 배치
print("3. 프롭 배치 중...")
local random = Random.new()
local placedPositions = {}

local function isValidPosition(pos)
	if math.sqrt(pos.X^2 + pos.Z^2) < Config.PROPS.MIN_DISTANCE_FROM_CENTER then return false end
	for _, p in ipairs(placedPositions) do
		if math.sqrt((pos.X - p.X)^2 + (pos.Z - p.Z)^2) < Config.PROPS.MIN_PROP_SPACING then
			return false
		end
	end
	return true
end

-- 기존 프롭 제거
local existingTrees = workspace:FindFirstChild("Trees")
if existingTrees then existingTrees:Destroy() end
local existingRocks = workspace:FindFirstChild("Rocks")
if existingRocks then existingRocks:Destroy() end

-- 나무
local treeFolder = Instance.new("Folder")
treeFolder.Name = "Trees"
treeFolder.Parent = workspace

local treesPlaced = 0
for i = 1, Config.PROPS.TREE_COUNT * 100 do
	if treesPlaced >= Config.PROPS.TREE_COUNT then break end
	local pos = Vector3.new(random:NextNumber(-halfSize + 10, halfSize - 10), 0, random:NextNumber(-halfSize + 10, halfSize - 10))
	if isValidPosition(pos) then
		local tree = PropFactory.CreateTree(random:NextNumber(Config.PROPS.TREE_MIN_SCALE, Config.PROPS.TREE_MAX_SCALE))
		if PropFactory.PlacePropOnTerrain(tree, pos) then
			tree.Parent = treeFolder
			table.insert(placedPositions, pos)
			treesPlaced = treesPlaced + 1
		else
			tree:Destroy()
		end
	end
end
print(string.format("  나무 %d개 배치 완료!", treesPlaced))

-- 바위
local rockFolder = Instance.new("Folder")
rockFolder.Name = "Rocks"
rockFolder.Parent = workspace

local rocksPlaced = 0
for i = 1, Config.PROPS.ROCK_COUNT * 100 do
	if rocksPlaced >= Config.PROPS.ROCK_COUNT then break end
	local pos = Vector3.new(random:NextNumber(-halfSize + 10, halfSize - 10), 0, random:NextNumber(-halfSize + 10, halfSize - 10))
	if isValidPosition(pos) then
		local rock = PropFactory.CreateRock(random:NextNumber(Config.PROPS.ROCK_MIN_SCALE, Config.PROPS.ROCK_MAX_SCALE))
		if PropFactory.PlacePropOnTerrain(rock, pos) then
			rock.Parent = rockFolder
			table.insert(placedPositions, pos)
			rocksPlaced = rocksPlaced + 1
		else
			rock:Destroy()
		end
	end
end
print(string.format("  바위 %d개 배치 완료!", rocksPlaced))

print("=== 맵 생성 완료! ===")
print(string.format("지형 크기: %d×%d 스터드", Config.MAP_SIZE, Config.MAP_SIZE))
print(string.format("총 프롭: %d개 (나무: %d, 바위: %d)", treesPlaced + rocksPlaced, treesPlaced, rocksPlaced))
