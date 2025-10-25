--[[
	MapGenerator Plugin
	편집 모드에서 맵을 생성할 수 있는 플러그인
]]

if not plugin then
	warn("이 스크립트는 Plugin으로만 실행됩니다")
	return
end

-- Toolbar와 버튼 생성
local toolbar = plugin:CreateToolbar("🎮 BattleTank")
local generateButton = toolbar:CreateButton(
	"Generate Map",
	"클릭하여 맵 생성 (지형 + 프롭)",
	"rbxasset://textures/ui/GuiImagePlaceholder.png"
)

print("🔌 [MapGenerator Plugin] 로드 완료")

-- 맵 생성 함수
local function generateMap()
	print("\n" .. string.rep("=", 50))
	print("🎮 맵 생성 시작!")
	print(string.rep("=", 50))

	local RS = game:GetService("ReplicatedStorage")
	local ChangeHistoryService = game:GetService("ChangeHistoryService")

	-- Config와 PropFactory 로드
	local Config = RS:FindFirstChild("Config")
	local PropFactory = RS:FindFirstChild("PropFactory")

	if not Config or not PropFactory then
		warn("❌ Config 또는 PropFactory를 찾을 수 없습니다!")
		warn("ReplicatedStorage에 모듈이 있는지 확인하세요.")
		print("현재 ReplicatedStorage 내용:")
		for _, child in ipairs(RS:GetChildren()) do
			print("  -", child.Name, child.ClassName)
		end
		return
	end

	Config = require(Config)
	PropFactory = require(PropFactory)
	print("✅ 모듈 로드 성공")

	-- Undo 포인트
	ChangeHistoryService:SetWaypoint("맵 생성 시작")

	-- 노이즈 함수들
	local function noise(x, z, s)
		return math.sin(x*s) * math.cos(z*s) * 0.5
			+ math.sin(x*s*2 + z*s) * 0.25
			+ math.cos(z*s*2 - x*s*0.5) * 0.25
	end

	local function blend(x, z)
		local d = math.sqrt(x*x + z*z)
		if d < Config.CENTER_FLAT_RADIUS then return 1
		elseif d < Config.CENTER_FLAT_RADIUS + Config.TERRAIN.CENTER_SMOOTHING then
			return 1 - (d - Config.CENTER_FLAT_RADIUS) / Config.TERRAIN.CENTER_SMOOTHING
		else return 0 end
	end

	local function height(x, z)
		local b = blend(x, z)
		local h = Config.TERRAIN.BASE_HEIGHT + noise(x, z, Config.TERRAIN.NOISE_SCALE) * Config.TERRAIN.NOISE_AMPLITUDE
		return Config.TERRAIN.CENTER_HEIGHT * b + h * (1 - b)
	end

	local function material(x, z)
		return noise(x, z, Config.TERRAIN.HUMIDITY_SCALE) > Config.TERRAIN.MUD_THRESHOLD
			and Config.TERRAIN.MUD_MATERIAL or Config.TERRAIN.GROUND_MATERIAL
	end

	-- 1. 지형 생성
	print("\n1️⃣ 지형 생성 중...")
	local terrain = workspace.Terrain
	terrain:Clear()

	local half = Config.MAP_SIZE / 2
	local voxel = Config.TERRAIN.VOXEL_SIZE
	local voxelCount = 0

	for x = -half, half, voxel do
		for z = -half, half, voxel do
			local h = height(x, z)
			for y = 0, h, voxel do
				terrain:FillBlock(
					CFrame.new(x, y, z),
					Vector3.new(voxel, voxel, voxel),
					material(x, z)
				)
				voxelCount = voxelCount + 1
			end
		end
		if x % 50 == 0 then
			local progress = (x + half) / Config.MAP_SIZE * 100
			print(string.format("   진행: %.0f%%", progress))
			task.wait()
		end
	end
	print(string.format("✅ 지형 생성 완료! (%d 복셀)", voxelCount))

	-- 2. 경계 벽
	print("\n2️⃣ 경계 벽 생성 중...")
	local walls = workspace:FindFirstChild("BoundaryWalls")
	if walls then walls:Destroy() end
	walls = Instance.new("Folder")
	walls.Name = "BoundaryWalls"
	walls.Parent = workspace

	local function createWall(name, size, pos)
		local w = Instance.new("Part")
		w.Name = name
		w.Size = size
		w.Position = pos
		w.Anchored = true
		w.CanCollide = true
		w.Transparency = Config.BOUNDARY.TRANSPARENCY
		w.Material = Config.BOUNDARY.MATERIAL
		w.Color = Config.BOUNDARY.COLOR
		w.Parent = walls
	end

	local bh = Config.BOUNDARY.HEIGHT
	local bt = Config.BOUNDARY.THICKNESS
	createWall("North", Vector3.new(Config.MAP_SIZE, bh, bt), Vector3.new(0, bh/2, half))
	createWall("South", Vector3.new(Config.MAP_SIZE, bh, bt), Vector3.new(0, bh/2, -half))
	createWall("East", Vector3.new(bt, bh, Config.MAP_SIZE), Vector3.new(half, bh/2, 0))
	createWall("West", Vector3.new(bt, bh, Config.MAP_SIZE), Vector3.new(-half, bh/2, 0))
	print("✅ 경계 벽 완료!")

	-- 3. 프롭 배치
	print("\n3️⃣ 프롭 배치 중...")
	local placed = {}
	local rand = Random.new()

	local function validPosition(p)
		if math.sqrt(p.X^2 + p.Z^2) < Config.PROPS.MIN_DISTANCE_FROM_CENTER then return false end
		for _, v in ipairs(placed) do
			if math.sqrt((p.X-v.X)^2 + (p.Z-v.Z)^2) < Config.PROPS.MIN_PROP_SPACING then
				return false
			end
		end
		return true
	end

	-- 나무
	local trees = workspace:FindFirstChild("Trees")
	if trees then trees:Destroy() end
	trees = Instance.new("Folder")
	trees.Name = "Trees"
	trees.Parent = workspace

	local treeCount = 0
	for i = 1, Config.PROPS.TREE_COUNT * 100 do
		if treeCount >= Config.PROPS.TREE_COUNT then break end
		local pos = Vector3.new(rand:NextNumber(-half+10, half-10), 0, rand:NextNumber(-half+10, half-10))
		if validPosition(pos) then
			local tree = PropFactory.CreateTree(rand:NextNumber(Config.PROPS.TREE_MIN_SCALE, Config.PROPS.TREE_MAX_SCALE))
			if PropFactory.PlacePropOnTerrain(tree, pos) then
				tree.Parent = trees
				table.insert(placed, pos)
				treeCount = treeCount + 1
			else
				tree:Destroy()
			end
		end
		if i % 50 == 0 then task.wait() end
	end
	print(string.format("   나무: %d개", treeCount))

	-- 바위
	local rocks = workspace:FindFirstChild("Rocks")
	if rocks then rocks:Destroy() end
	rocks = Instance.new("Folder")
	rocks.Name = "Rocks"
	rocks.Parent = workspace

	local rockCount = 0
	for i = 1, Config.PROPS.ROCK_COUNT * 100 do
		if rockCount >= Config.PROPS.ROCK_COUNT then break end
		local pos = Vector3.new(rand:NextNumber(-half+10, half-10), 0, rand:NextNumber(-half+10, half-10))
		if validPosition(pos) then
			local rock = PropFactory.CreateRock(rand:NextNumber(Config.PROPS.ROCK_MIN_SCALE, Config.PROPS.ROCK_MAX_SCALE))
			if PropFactory.PlacePropOnTerrain(rock, pos) then
				rock.Parent = rocks
				table.insert(placed, pos)
				rockCount = rockCount + 1
			else
				rock:Destroy()
			end
		end
		if i % 50 == 0 then task.wait() end
	end
	print(string.format("   바위: %d개", rockCount))
	print("✅ 프롭 배치 완료!")

	-- Undo 포인트
	ChangeHistoryService:SetWaypoint("맵 생성 완료")

	print("\n" .. string.rep("=", 50))
	print("🎉 맵 생성 완료!")
	print(string.format("   맵 크기: %d × %d 스터드", Config.MAP_SIZE, Config.MAP_SIZE))
	print(string.format("   총 프롭: %d개 (나무: %d, 바위: %d)", treeCount + rockCount, treeCount, rockCount))
	print(string.rep("=", 50) .. "\n")
end

-- 버튼 클릭 이벤트
generateButton.Click:Connect(function()
	local success, err = pcall(generateMap)
	if not success then
		warn("❌ 맵 생성 실패:", err)
	end
end)
