--[[
	setupSpawns.server.lua
	플레이어 스폰 위치를 중앙 평지에 자동 설정
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

-- 기존 스폰 위치 제거
local function clearExistingSpawns()
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj:IsA("SpawnLocation") then
			obj:Destroy()
		end
	end
end

-- 지형 높이 계산
local function getTerrainHeight(x, z)
	local terrain = workspace.Terrain
	local position = Vector3.new(x, 0, z)

	local region = Region3.new(
		position - Vector3.new(2, 100, 2),
		position + Vector3.new(2, 100, 2)
	)
	region = region:ExpandToGrid(4)

	local materials, sizes = terrain:ReadVoxels(region, 4)
	local size = materials.Size

	-- 가장 높은 지형 찾기
	local highestY = Config.TERRAIN.CENTER_HEIGHT
	for xi = 1, size.X do
		for zi = 1, size.Z do
			for yi = size.Y, 1, -1 do
				if materials[xi][yi][zi] ~= Enum.Material.Air then
					local worldY = region.CFrame.Y - region.Size.Y/2 + (yi - 0.5) * 4
					if worldY > highestY then
						highestY = worldY
					end
					break
				end
			end
		end
	end

	return highestY
end

-- 스폰 위치 생성
local function createSpawnLocations()
	print("🎯 [SpawnSetup] 스폰 위치 생성 중...")

	clearExistingSpawns()

	-- 맵 전체에 분산 배치 (8개)
	local spawnCount = 8
	local mapRadius = Config.MAP_SIZE / 2 - 100  -- 경계에서 안쪽으로
	local random = Random.new()

	-- 원형으로 고르게 분산
	for i = 1, spawnCount do
		local angle = (i / spawnCount) * math.pi * 2 + random:NextNumber(-0.3, 0.3)  -- 약간 랜덤
		local distance = random:NextNumber(mapRadius * 0.3, mapRadius * 0.8)  -- 중간~외곽

		local x = math.cos(angle) * distance
		local z = math.sin(angle) * distance

		-- 지형 높이 계산
		local terrainHeight = getTerrainHeight(x, z)
		local spawnY = terrainHeight + 2

		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Spawn" .. i
		spawn.Size = Vector3.new(8, 1, 8)
		spawn.Position = Vector3.new(x, spawnY, z)
		spawn.Anchored = true
		spawn.CanCollide = true
		spawn.Transparency = 0.3
		spawn.BrickColor = BrickColor.new("Bright green")
		spawn.TopSurface = Enum.SurfaceType.Smooth
		spawn.BottomSurface = Enum.SurfaceType.Smooth

		-- 모든 팀이 사용 가능
		spawn.Neutral = true
		spawn.Duration = 0  -- 즉시 리스폰

		spawn.Parent = workspace
	end

	print(string.format("✅ [SpawnSetup] 스폰 위치 %d개 생성 완료 (맵 전체 분산)", spawnCount))
end

-- 지형 생성 후 실행 (4초 대기)
wait(4)
createSpawnLocations()
