--[[
	QuickMapGen.server.lua
	편집 모드에서 맵을 자동 생성하는 스크립트
]]

local RunService = game:GetService("RunService")

-- Studio 편집 모드에서만 실행
if not RunService:IsRunning() then
	print("🎮 [QuickMapGen] 편집 모드 감지 - 맵 생성 시작")

	local RS = game:GetService("ReplicatedStorage")

	-- Config와 PropFactory 로드
	local Config = RS:FindFirstChild("Config")
	local PropFactory = RS:FindFirstChild("PropFactory")

	if not Config or not PropFactory then
		warn("❌ [QuickMapGen] Config 또는 PropFactory 모듈을 찾을 수 없습니다!")
		warn("ReplicatedStorage 구조:", RS:GetChildren())
		return
	end

	print("✅ [QuickMapGen] 모듈 로드 성공")
	Config = require(Config)
	PropFactory = require(PropFactory)

	-- 노이즈 함수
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

	-- 지형 생성
	print("1️⃣ [QuickMapGen] 지형 생성 중...")
	local terrain = workspace.Terrain
	terrain:Clear()

	local half = Config.MAP_SIZE / 2
	local voxel = Config.TERRAIN.VOXEL_SIZE

	for x = -half, half, voxel do
		for z = -half, half, voxel do
			local h = height(x, z)
			for y = 0, h, voxel do
				terrain:FillBlock(CFrame.new(x, y, z), Vector3.new(voxel, voxel, voxel), material(x, z))
			end
		end
		if x % 50 == 0 then
			task.wait()  -- Studio 멈춤 방지
		end
	end
	print("✅ [QuickMapGen] 지형 생성 완료!")

	-- 경계 벽
	print("2️⃣ [QuickMapGen] 경계 벽 생성 중...")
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
	print("✅ [QuickMapGen] 경계 벽 완료!")

	-- 프롭 배치
	print("3️⃣ [QuickMapGen] 프롭 배치 중...")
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
	print(string.format("✅ [QuickMapGen] 나무 %d개 배치 완료", treeCount))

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
	print(string.format("✅ [QuickMapGen] 바위 %d개 배치 완료", rockCount))

	print("🎉 [QuickMapGen] 맵 생성 완료!")
	print(string.format("   맵 크기: %d × %d 스터드", Config.MAP_SIZE, Config.MAP_SIZE))
	print(string.format("   총 프롭: %d개 (나무: %d, 바위: %d)", treeCount + rockCount, treeCount, rockCount))
else
	print("⏭️ [QuickMapGen] 게임 실행 모드 - 스킵 (generateTerrain.server.lua 사용)")
end
