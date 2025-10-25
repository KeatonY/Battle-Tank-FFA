--[[
	tankSpawner.server.lua
	Heavy Tank를 플레이어 수만큼 스폰하고 파괴 시 리스폰 관리
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

-- 탱크 템플릿 (workspace에서 가져옴)
local tankTemplate = workspace:WaitForChild("Havy Tank", 10)

if not tankTemplate then
	warn("❌ [TankSpawner] workspace에 'Havy Tank' 모델을 찾을 수 없습니다!")
	return
end

-- 원본 탱크의 위치 저장 (나중에 스폰 위치 체크에서 제외하기 위해)
local originalTankPosition = nil
if tankTemplate.PrimaryPart then
	originalTankPosition = tankTemplate.PrimaryPart.Position
elseif tankTemplate:FindFirstChildWhichIsA("BasePart") then
	originalTankPosition = tankTemplate:FindFirstChildWhichIsA("BasePart").Position
end

-- 탱크 템플릿을 ServerStorage로 이동 (복사용)
tankTemplate.Parent = game:GetService("ServerStorage")
print("✅ [TankSpawner] Havy Tank 템플릿 로드 완료")
print("🔧 [TankSpawner] 코드 버전: 2025-01-25 업데이트됨 - 예약 시스템 적용")

-- 활성 탱크 추적
local activeTanks = {}
local reservedSpawnPositions = {}  -- 이미 예약된 스폰 위치들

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
	local highestY = 0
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

-- 스폰 위치 유효성 검사
local function isValidSpawnPosition(position)
	-- 맵 경계 체크
	local halfSize = Config.MAP_SIZE / 2 - 20
	if math.abs(position.X) > halfSize or math.abs(position.Z) > halfSize then
		return false
	end

	-- 이미 예약된 위치와의 거리 체크
	for _, reservedPos in pairs(reservedSpawnPositions) do
		local distance = (reservedPos - position).Magnitude
		if distance < Config.TANK.MIN_SPAWN_DISTANCE then
			return false
		end
	end

	-- 실제 탱크들과의 거리 체크
	for _, tank in pairs(activeTanks) do
		if tank and tank.PrimaryPart then
			local distance = (tank.PrimaryPart.Position - position).Magnitude
			if distance < Config.TANK.MIN_SPAWN_DISTANCE then
				return false
			end
		end
	end

	return true
end

-- 플레이어 스폰 위치 근처에서 탱크 스폰 위치 찾기
local function getSpawnNearPlayerSpawn(playerSpawnIndex, useRandomOffset)
	-- 플레이어 스폰 위치 가져오기
	local playerSpawns = {}
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj:IsA("SpawnLocation") then
			table.insert(playerSpawns, obj.Position)
		end
	end

	if #playerSpawns == 0 then
		warn("⚠️ [TankSpawner] 플레이어 스폰 위치를 찾을 수 없음")
		local terrainHeight = getTerrainHeight(0, 0)
		return Vector3.new(0, terrainHeight + Config.TANK.SPAWN_HEIGHT_OFFSET, 0)
	end

	-- 각 탱크를 다른 플레이어 스폰 포인트 근처에 배치 (순환)
	local spawnIndex = ((playerSpawnIndex - 1) % #playerSpawns) + 1
	local targetSpawn = playerSpawns[spawnIndex]

	print(string.format("🔍 [TankSpawner] Tank #%d - 타겟 스폰포인트 #%d (%.1f, %.1f, %.1f)",
		playerSpawnIndex, spawnIndex, targetSpawn.X, targetSpawn.Y, targetSpawn.Z))

	-- 첫 번째 탱크는 가까이, 나머지는 멀리 배치
	local minDistance, maxDistance
	if playerSpawnIndex == 1 then
		-- 첫 번째 탱크: 플레이어 스폰 근처 (30-60 스터드)
		minDistance = 30
		maxDistance = 60
		print(string.format("🔍 [TankSpawner] Tank #%d 스폰 시도 (가까이) - 거리범위: %.0f-%.0f",
			playerSpawnIndex, minDistance, maxDistance))
	else
		-- 나머지 탱크: 멀리 배치 (200-300 스터드)
		minDistance = 200
		maxDistance = 300
		print(string.format("🔍 [TankSpawner] Tank #%d 스폰 시도 (멀리) - 거리범위: %.0f-%.0f",
			playerSpawnIndex, minDistance, maxDistance))
	end

	-- 스폰 위치 주변에 탱크 배치
	local random = Random.new(tick() + playerSpawnIndex)  -- 시드에 tankId 추가로 다른 결과 보장
	for attempt = 1, Config.TANK.MAX_SPAWN_ATTEMPTS do
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(minDistance, maxDistance)

		local x = targetSpawn.X + math.cos(angle) * distance
		local z = targetSpawn.Z + math.sin(angle) * distance

		-- 지형 높이 계산
		local terrainHeight = getTerrainHeight(x, z)
		local spawnY = terrainHeight + Config.TANK.SPAWN_HEIGHT_OFFSET

		local position = Vector3.new(x, spawnY, z)

		if isValidSpawnPosition(position) then
			print(string.format("🎯 [TankSpawner] Tank #%d 스폰 위치 찾음: 스폰포인트 #%d 기준, 거리 %.1f",
				playerSpawnIndex, spawnIndex, distance))
			return position
		end
	end

	-- 실패하면 더 멀리 배치 (강제 - 유효성 검사 없이)
	warn(string.format("⚠️ [TankSpawner] Tank #%d - 적절한 위치 못찾음, 강제 배치", playerSpawnIndex))
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = maxDistance + 100  -- 훨씬 더 멀리 (400 스터드)
	local x = targetSpawn.X + math.cos(angle) * distance
	local z = targetSpawn.Z + math.sin(angle) * distance
	local terrainHeight = getTerrainHeight(x, z)
	local forcedPos = Vector3.new(x, terrainHeight + Config.TANK.SPAWN_HEIGHT_OFFSET, z)
	print(string.format("⚠️ [TankSpawner] Tank #%d - 강제 배치: (%.1f, %.1f, %.1f)",
		playerSpawnIndex, forcedPos.X, forcedPos.Y, forcedPos.Z))
	return forcedPos
end

-- 랜덤 스폰 위치 생성 (백업용)
local function getRandomSpawnPosition()
	local halfSize = Config.MAP_SIZE / 2 - 30
	local random = Random.new()

	for attempt = 1, Config.TANK.MAX_SPAWN_ATTEMPTS do
		local x = random:NextNumber(-halfSize, halfSize)
		local z = random:NextNumber(-halfSize, halfSize)

		-- 지형 높이 계산
		local terrainHeight = getTerrainHeight(x, z)
		local spawnY = terrainHeight + Config.TANK.SPAWN_HEIGHT_OFFSET

		local position = Vector3.new(x, spawnY, z)

		if isValidSpawnPosition(position) then
			return position
		end
	end

	-- 적절한 위치를 못 찾으면 중앙 평지에 스폰
	warn("⚠️ [TankSpawner] 적절한 스폰 위치를 찾지 못함 - 중앙에 스폰")
	local terrainHeight = getTerrainHeight(0, 0)
	return Vector3.new(0, terrainHeight + Config.TANK.SPAWN_HEIGHT_OFFSET, 0)
end

-- 탱크 스폰
local function spawnTank(tankId)
	print(string.format("⏳ [TankSpawner] Tank #%d 스폰 프로세스 시작...", tankId))

	-- 플레이어 스폰 근처에 배치 (항상 200-300 스터드 거리)
	local position = getSpawnNearPlayerSpawn(tankId)

	if not position then
		error(string.format("❌ [TankSpawner] Tank #%d - 스폰 위치를 찾을 수 없음!", tankId))
		return
	end

	-- 위치 예약 (다른 탱크가 같은 위치 선택 방지)
	reservedSpawnPositions[tankId] = position
	print(string.format("📍 [TankSpawner] Tank #%d 위치 예약: (%.1f, %.1f, %.1f)",
		tankId, position.X, position.Y, position.Z))

	-- 탱크 복제
	local newTank = tankTemplate:Clone()
	newTank.Name = "Havy Tank " .. tankId

	-- 먼저 workspace에 추가 (위치 설정 전)
	newTank.Parent = workspace
	activeTanks[tankId] = newTank

	-- workspace에 추가한 후 위치 설정
	task.wait(0.1)  -- 모델이 완전히 로드될 때까지 대기

	-- VehicleSeat를 찾아서 위치 기준으로 사용
	local vehicleSeat = newTank:FindFirstChildOfClass("VehicleSeat", true)

	if vehicleSeat then
		-- VehicleSeat의 현재 위치 저장
		local seatOffset = vehicleSeat.Position - (newTank.PrimaryPart and newTank.PrimaryPart.Position or vehicleSeat.Position)

		-- VehicleSeat가 목표 위치에 오도록 모델 이동
		local targetCFrame = CFrame.new(position)
		if newTank.PrimaryPart then
			newTank:SetPrimaryPartCFrame(targetCFrame)
		else
			newTank:MoveTo(position)
		end

		print(string.format("✅ [TankSpawner] Tank #%d VehicleSeat 기준 위치 설정: (%.1f, %.1f, %.1f)",
			tankId, position.X, position.Y, position.Z))
	elseif newTank.PrimaryPart then
		newTank:SetPrimaryPartCFrame(CFrame.new(position))
		print(string.format("✅ [TankSpawner] Tank #%d PrimaryPart로 위치 설정: (%.1f, %.1f, %.1f)",
			tankId, position.X, position.Y, position.Z))
	else
		-- VehicleSeat도 PrimaryPart도 없으면 MoveTo 사용
		newTank:MoveTo(position)
		print(string.format("⚠️ [TankSpawner] Tank #%d MoveTo 사용: (%.1f, %.1f, %.1f)",
			tankId, position.X, position.Y, position.Z))
	end

	-- 실제 배치된 위치 확인 (VehicleSeat 기준)
	task.wait(0.1)
	if vehicleSeat then
		print(string.format("🔍 [TankSpawner] Tank #%d VehicleSeat 실제 위치: (%.1f, %.1f, %.1f)",
			tankId, vehicleSeat.Position.X, vehicleSeat.Position.Y, vehicleSeat.Position.Z))
	else
		local actualPos = newTank.PrimaryPart and newTank.PrimaryPart.Position or Vector3.new(0,0,0)
		print(string.format("🔍 [TankSpawner] Tank #%d 실제 위치: (%.1f, %.1f, %.1f)",
			tankId, actualPos.X, actualPos.Y, actualPos.Z))
	end

	-- 다른 탱크들과의 거리 계산 (VehicleSeat 기준)
	local distances = {}
	for id, otherTank in pairs(activeTanks) do
		if id ~= tankId and otherTank then
			local otherSeat = otherTank:FindFirstChildOfClass("VehicleSeat", true)
			if otherSeat and vehicleSeat then
				local dist = (otherSeat.Position - vehicleSeat.Position).Magnitude
				table.insert(distances, string.format("Tank#%d: %.1f", id, dist))
			end
		end
	end

	print(string.format("🚜 [TankSpawner] Tank #%d 스폰 완료 | 거리: [%s]",
		tankId, #distances > 0 and table.concat(distances, ", ") or "첫 탱크"))

	-- 파괴 감지
	setupDestructionDetection(newTank, tankId)

	return newTank
end

-- 탱크 파괴 감지 설정
function setupDestructionDetection(tank, tankId)
	local destroyed = false  -- 중복 호출 방지

	-- 파괴 처리 함수
	local function handleDestruction()
		if destroyed then return end
		destroyed = true
		onTankDestroyed(tank, tankId)
	end

	-- 1. Humanoid 감지
	local humanoid = tank:FindFirstChildOfClass("Humanoid", true)
	if humanoid then
		humanoid.Died:Connect(handleDestruction)
		print(string.format("🔍 [TankSpawner] Tank #%d - Humanoid 감지 설정", tankId))
	end

	-- 2. 모델 자체가 제거되는지 감지
	tank.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			handleDestruction()
		end
	end)

	-- 3. PrimaryPart 감지
	if tank.PrimaryPart then
		tank.PrimaryPart.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				handleDestruction()
			end
		end)

		-- 4. PrimaryPart가 폭파로 부서지는 경우 (Breaking 감지)
		tank.PrimaryPart:GetPropertyChangedSignal("Parent"):Connect(function()
			if not tank.PrimaryPart or tank.PrimaryPart.Parent == nil then
				handleDestruction()
			end
		end)
	end

	-- 5. 모든 파트가 사라지는지 주기적 체크 (더 빠르게)
	local initialPartCount = 0
	for _, obj in ipairs(tank:GetDescendants()) do
		if obj:IsA("BasePart") then
			initialPartCount = initialPartCount + 1
		end
	end

	print(string.format("🔍 [TankSpawner] Tank #%d - 초기 파트 개수: %d", tankId, initialPartCount))

	task.spawn(function()
		while tank and tank.Parent and not destroyed do
			task.wait(0.5)  -- 0.5초마다 체크 (더 빠르게)

			if not tank or not tank.Parent then
				handleDestruction()
				break
			end

			-- 현재 파트 개수 확인
			local currentPartCount = 0
			for _, obj in ipairs(tank:GetDescendants()) do
				if obj:IsA("BasePart") then
					currentPartCount = currentPartCount + 1
				end
			end

			-- 초기 파트의 50% 이상 사라지면 파괴로 간주
			local threshold = math.max(3, initialPartCount * 0.5)
			if currentPartCount < threshold then
				print(string.format("💥 [TankSpawner] Tank #%d - 파트 손실 감지 (%d/%d개, 기준: %.0f)",
					tankId, currentPartCount, initialPartCount, threshold))
				handleDestruction()
				break
			end
		end
	end)

	-- 6. 폭발 감지 (Explosion 이벤트)
	for _, part in ipairs(tank:GetDescendants()) do
		if part:IsA("BasePart") then
			-- ChildAdded로 폭발 감지
			part.ChildAdded:Connect(function(child)
				if child:IsA("Explosion") then
					print(string.format("💣 [TankSpawner] Tank #%d - 폭발 감지!", tankId))
					-- 폭발 후 1초 뒤 상태 체크
					task.delay(1, function()
						if not destroyed then
							local currentPartCount = 0
							for _, obj in ipairs(tank:GetDescendants()) do
								if obj:IsA("BasePart") then
									currentPartCount = currentPartCount + 1
								end
							end
							if currentPartCount < initialPartCount * 0.7 then
								print(string.format("💥 [TankSpawner] Tank #%d - 폭발로 인한 파괴 확인", tankId))
								handleDestruction()
							end
						end
					end)
				end
			end)
		end
	end

	print(string.format("✅ [TankSpawner] Tank #%d - 파괴 감지 시스템 활성화", tankId))
end

-- 탱크 파괴 처리
function onTankDestroyed(tank, tankId)
	print(string.format("💥 [TankSpawner] Tank #%d 파괴됨", tankId))

	-- 활성 탱크 목록에서 제거
	activeTanks[tankId] = nil

	-- 예약된 위치도 제거 (tankId 인덱스로)
	if reservedSpawnPositions[tankId] then
		reservedSpawnPositions[tankId] = nil
	end

	-- 잔해 처리 (이미 파괴되어 없을 수도 있음)
	if tank and tank.Parent then
		task.delay(Config.TANK.WRECKAGE_CLEANUP_TIME, function()
			if tank and tank.Parent then
				print(string.format("🧹 [TankSpawner] Tank #%d 잔해 치우는 중...", tankId))
				tank:Destroy()
			end
		end)
	end

	-- 리스폰 예약
	task.delay(Config.TANK.RESPAWN_TIME, function()
		print(string.format("♻️ [TankSpawner] Tank #%d 리스폰 중...", tankId))
		spawnTank(tankId)
	end)
end

-- 초기 스폰 (플레이어 수 기반)
local function initializeTanks()
	print("\n" .. string.rep("=", 50))
	print("🚜 [TankSpawner] 탱크 스폰 시작")
	print(string.rep("=", 50))

	-- 현재 접속한 플레이어 수 확인
	local playerCount = #Players:GetPlayers()

	-- 플레이어 수 + 1 (리스폰 테스트용), 최대 8개
	local tankCount = math.min(playerCount + 1, 8)

	print(string.format("   플레이어: %d명", playerCount))
	print(string.format("   스폰할 탱크: %d대 (플레이어 + 1)", tankCount))

	-- 탱크 스폰 (각 탱크는 다른 스폰 포인트 근처에)
	for i = 1, tankCount do
		-- i번째 탱크는 i번째 스폰 포인트로부터 200-300 스터드 거리에 배치
		spawnTank(i)
		task.wait(0.5)  -- 스폰 간격 (물리 안정화 대기)
	end

	print(string.rep("=", 50))
	print(string.format("✅ [TankSpawner] 총 %d대 탱크 스폰 완료", tankCount))
	print(string.rep("=", 50) .. "\n")
end

-- 플레이어 입장/퇴장 시 탱크 수 조정
Players.PlayerAdded:Connect(function(player)
	print(string.format("👤 [TankSpawner] 플레이어 입장: %s", player.Name))

	local playerCount = #Players:GetPlayers()

	-- 플레이어가 2명 이상일 때만 탱크 추가
	if playerCount < 2 then
		return
	end

	-- 현재 탱크 수 확인
	local currentTankCount = 0
	for _ in pairs(activeTanks) do
		currentTankCount = currentTankCount + 1
	end

	local neededTanks = math.clamp(playerCount, 2, 8)

	-- 부족하면 추가 스폰
	if currentTankCount < neededTanks then
		print(string.format("🔧 [TankSpawner] 탱크 추가 스폰: %d → %d대", currentTankCount, neededTanks))
		for i = currentTankCount + 1, neededTanks do
			spawnTank(i)
			task.wait(0.5)  -- 스폰 간격
		end
	end
end)

-- 스크립트 시작
wait(6)  -- 지형/프롭 생성 대기
initializeTanks()
