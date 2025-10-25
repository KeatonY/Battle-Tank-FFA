--[[
	propScatter.server.lua
	나무와 바위를 맵에 자연스럽게 배치
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local PropFactory = require(ReplicatedStorage:WaitForChild("PropFactory"))

local random = Random.new()

-- 배치된 프롭 위치 저장 (간격 체크용)
local placedPositions = {}

-- 두 위치 간 거리 계산
local function getDistance(pos1, pos2)
	local dx = pos1.X - pos2.X
	local dz = pos1.Z - pos2.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- 위치가 유효한지 체크 (중앙 평지 회피, 다른 프롭과 간격 유지)
local function isValidPosition(position)
	-- 중앙 평지 영역 회피
	local distanceFromCenter = math.sqrt(position.X * position.X + position.Z * position.Z)
	if distanceFromCenter < Config.PROPS.MIN_DISTANCE_FROM_CENTER then
		return false
	end

	-- 다른 프롭과의 최소 간격 체크
	for _, placedPos in ipairs(placedPositions) do
		if getDistance(position, placedPos) < Config.PROPS.MIN_PROP_SPACING then
			return false
		end
	end

	return true
end

-- 랜덤 위치 생성
local function getRandomPosition()
	local halfSize = Config.MAP_SIZE / 2
	return Vector3.new(
		random:NextNumber(-halfSize + 10, halfSize - 10),
		0,
		random:NextNumber(-halfSize + 10, halfSize - 10)
	)
end

-- 나무 배치
local function scatterTrees()
	print("=== 나무 배치 시작 ===")

	local treeFolder = Instance.new("Folder")
	treeFolder.Name = "Trees"
	treeFolder.Parent = workspace

	local treesPlaced = 0
	local attempts = 0
	local maxAttempts = Config.PROPS.MAX_PLACEMENT_ATTEMPTS

	while treesPlaced < Config.PROPS.TREE_COUNT and attempts < maxAttempts * Config.PROPS.TREE_COUNT do
		attempts = attempts + 1

		-- 랜덤 위치 생성
		local position = getRandomPosition()

		-- 위치 유효성 체크
		if isValidPosition(position) then
			-- 나무 스케일 랜덤
			local scale = random:NextNumber(Config.PROPS.TREE_MIN_SCALE, Config.PROPS.TREE_MAX_SCALE)

			-- 나무 생성
			local tree = PropFactory.CreateTree(scale)

			-- 지형 위에 배치
			if PropFactory.PlacePropOnTerrain(tree, position) then
				tree.Parent = treeFolder
				table.insert(placedPositions, Vector3.new(position.X, 0, position.Z))
				treesPlaced = treesPlaced + 1

				-- 진행상황 출력
				if treesPlaced % 10 == 0 then
					print(string.format("나무 배치: %d / %d", treesPlaced, Config.PROPS.TREE_COUNT))
				end
			else
				tree:Destroy()
			end
		end
	end

	print(string.format("나무 배치 완료: %d개 (시도: %d회)", treesPlaced, attempts))
end

-- 바위 배치
local function scatterRocks()
	print("=== 바위 배치 시작 ===")

	local rockFolder = Instance.new("Folder")
	rockFolder.Name = "Rocks"
	rockFolder.Parent = workspace

	local rocksPlaced = 0
	local attempts = 0
	local maxAttempts = Config.PROPS.MAX_PLACEMENT_ATTEMPTS

	while rocksPlaced < Config.PROPS.ROCK_COUNT and attempts < maxAttempts * Config.PROPS.ROCK_COUNT do
		attempts = attempts + 1

		-- 랜덤 위치 생성
		local position = getRandomPosition()

		-- 위치 유효성 체크
		if isValidPosition(position) then
			-- 바위 스케일 랜덤
			local scale = random:NextNumber(Config.PROPS.ROCK_MIN_SCALE, Config.PROPS.ROCK_MAX_SCALE)

			-- 바위 생성
			local rock = PropFactory.CreateRock(scale)

			-- 지형 위에 배치
			if PropFactory.PlacePropOnTerrain(rock, position) then
				rock.Parent = rockFolder
				table.insert(placedPositions, Vector3.new(position.X, 0, position.Z))
				rocksPlaced = rocksPlaced + 1

				-- 진행상황 출력
				if rocksPlaced % 10 == 0 then
					print(string.format("바위 배치: %d / %d", rocksPlaced, Config.PROPS.ROCK_COUNT))
				end
			else
				rock:Destroy()
			end
		end
	end

	print(string.format("바위 배치 완료: %d개 (시도: %d회)", rocksPlaced, attempts))
end

-- 메인 실행 함수
local function scatterProps()
	print("=== 프롭 배치 시작 ===")

	-- 나무 배치
	scatterTrees()

	-- 바위 배치
	scatterRocks()

	print("=== 프롭 배치 완료 ===")
	print(string.format("총 배치된 프롭: %d개", #placedPositions))
end

-- 스크립트 실행 (지형 생성 후 실행)
print("프롭 배치 스크립트 로드됨")
wait(3)  -- 지형 생성 대기
scatterProps()
