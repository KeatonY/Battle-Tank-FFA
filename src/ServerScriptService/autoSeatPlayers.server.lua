--[[
	autoSeatPlayers.server.lua
	플레이어가 스폰되면 자동으로 가까운 탱크에 태움
]]

local Players = game:GetService("Players")

-- 가장 가까운 탱크 찾기
local function findNearestTank(position)
	local nearestTank = nil
	local nearestDistance = math.huge

	for _, obj in ipairs(workspace:GetChildren()) do
		if obj.Name:match("Havy Tank") and obj:IsA("Model") then
			-- VehicleSeat 찾기
			local seat = obj:FindFirstChildOfClass("VehicleSeat", true)
			if seat and not seat.Occupant then  -- 비어있는 시트
				local distance = (seat.Position - position).Magnitude
				if distance < nearestDistance then
					nearestDistance = distance
					nearestTank = seat
				end
			end
		end
	end

	return nearestTank, nearestDistance
end

-- 플레이어를 탱크에 태우기
local function seatPlayerInTank(player, character)
	-- 약간 대기 (캐릭터 완전히 로드될 때까지)
	task.wait(0.5)

	if not character or not character.Parent then
		return
	end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then
		return
	end

	-- 가까운 탱크 찾기 (50스터드 이내)
	local nearestSeat, distance = findNearestTank(humanoidRootPart.Position)

	if nearestSeat and distance < 50 then
		-- 탱크로 순간이동
		humanoidRootPart.CFrame = nearestSeat.CFrame + Vector3.new(0, 3, 0)

		-- 약간 대기 후 착석
		task.wait(0.1)
		nearestSeat:Sit(character.Humanoid)

		print(string.format("🚜 [AutoSeat] %s을(를) 탱크에 탑승시킴 (거리: %.1f)", player.Name, distance))
	else
		if distance >= 50 then
			print(string.format("⚠️ [AutoSeat] %s - 가까운 탱크 없음 (거리: %.1f)", player.Name, distance))
		else
			print(string.format("⚠️ [AutoSeat] %s - 사용 가능한 탱크 없음", player.Name))
		end
	end
end

-- 플레이어 추가 이벤트
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		seatPlayerInTank(player, character)
	end)
end)

-- 이미 접속한 플레이어 처리
for _, player in ipairs(Players:GetPlayers()) do
	if player.Character then
		seatPlayerInTank(player, player.Character)
	end

	player.CharacterAdded:Connect(function(character)
		seatPlayerInTank(player, character)
	end)
end

print("✅ [AutoSeat] 자동 탱크 탑승 시스템 로드 완료")
