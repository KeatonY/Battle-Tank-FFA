--[[
	tankHealthSystem.server.lua
	탱크에 체력 시스템을 추가하여 확실한 파괴 감지
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

-- 탱크 체력 추적
local tankHealths = {}

-- 탱크에 체력 시스템 추가
local function setupTankHealth(tank)
	if not tank:IsA("Model") or not tank.Name:match("Havy Tank") then
		return
	end

	-- 초기 체력 설정
	local maxHealth = 100
	tankHealths[tank] = maxHealth

	print(string.format("❤️ [TankHealth] %s - 체력 시스템 활성화 (HP: %d)", tank.Name, maxHealth))

	-- 모든 파트에 데미지 감지 추가
	local hitCooldown = {}  -- 같은 포탄의 중복 히트 방지

	for _, obj in ipairs(tank:GetDescendants()) do
		if obj:IsA("BasePart") then
			-- Touched 이벤트로 포탄 감지
			obj.Touched:Connect(function(otherPart)
				if not tankHealths[tank] then return end

				-- 자신의 탱크 파트 제외
				if otherPart:IsDescendantOf(tank) then
					return
				end

				-- 다른 탱크 파트 제외 (탱크끼리 충돌은 데미지 없음)
				if otherPart.Parent and otherPart.Parent:IsA("Model") and otherPart.Parent.Name:match("Havy Tank") then
					return
				end

				-- 환경 오브젝트 제외 (지형, 나무, 바위, 경계벽, 플레이어)
				if otherPart.Name == "Terrain" then return end
				if otherPart.Name == "Baseplate" then return end
				if otherPart.Name == "Foliage" or otherPart.Name == "Trunk" then return end
				if otherPart.Name == "Rock" then return end
				if otherPart.Parent and otherPart.Parent.Name == "Trees" then return end
				if otherPart.Parent and otherPart.Parent.Name == "Rocks" then return end
				if otherPart.Parent and otherPart.Parent.Name == "BoundaryWalls" then return end
				-- 플레이어 캐릭터 제외
				if otherPart.Parent and otherPart.Parent:IsA("Model") and otherPart.Parent:FindFirstChildOfClass("Humanoid") then
					return
				end

				-- 포탄인지 확인 (다양한 패턴)
				local isCannonBall = false
				local cannonBall = nil

				-- 패턴 1: 파트 이름에 "Ball" 또는 "Cannon" 포함
				if otherPart.Name:lower():match("ball") or otherPart.Name:lower():match("cannon") then
					isCannonBall = true
					cannonBall = otherPart
				end

				-- 패턴 2: 부모 이름 확인
				if otherPart.Parent and (otherPart.Parent.Name:lower():match("ball") or otherPart.Parent.Name:lower():match("cannon")) then
					isCannonBall = true
					cannonBall = otherPart.Parent
				end

				-- 패턴 3: Part 속성 확인 (포탄은 보통 작고 구형)
				-- BasePart만 Shape 속성이 있음 (Terrain, WedgePart 제외)
				if otherPart:IsA("Part") and otherPart.Shape == Enum.PartType.Ball and otherPart.Size.Magnitude < 10 then
					-- Rock은 제외 (Rock Parent 또는 Rocks 폴더)
					if not (otherPart.Name == "Rock" or (otherPart.Parent and otherPart.Parent.Name == "Rocks")) then
						isCannonBall = true
						cannonBall = otherPart
					end
				end

				if isCannonBall and cannonBall then
					-- 쿨다운 체크 (같은 포탄 중복 방지)
					if hitCooldown[cannonBall] then return end
					hitCooldown[cannonBall] = true
					task.delay(0.5, function() hitCooldown[cannonBall] = nil end)

					-- 데미지 적용
					local damage = 25  -- 포탄 1발당 25 데미지
					tankHealths[tank] = tankHealths[tank] - damage

					print(string.format("🎯 [TankHealth] %s 피격! HP: %d/%d (-%d) [충돌: %s]",
						tank.Name, tankHealths[tank], maxHealth, damage, otherPart.Name))

					-- 체력이 0 이하면 파괴
					if tankHealths[tank] <= 0 then
						print(string.format("💥 [TankHealth] %s 파괴됨! (HP: 0)", tank.Name))
						tankHealths[tank] = nil

						-- 탱크를 파괴 (폭발 효과)
						local explosion = Instance.new("Explosion")
						explosion.Position = tank.PrimaryPart and tank.PrimaryPart.Position or tank:GetPivot().Position
						explosion.BlastRadius = 20
						explosion.BlastPressure = 500000
						explosion.Parent = workspace

						-- 0.5초 후 탱크 제거 (폭발 효과 후)
						task.delay(0.5, function()
							if tank and tank.Parent then
								tank:Destroy()
							end
						end)
					end
				end
			end)
		end
	end

	-- 탱크가 제거되면 체력 정보도 제거
	tank.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			tankHealths[tank] = nil
		end
	end)
end

-- 기존 탱크 체력 설정
for _, obj in ipairs(workspace:GetChildren()) do
	if obj.Name:match("Havy Tank") then
		setupTankHealth(obj)
	end
end

-- 새로 추가되는 탱크 감지
workspace.ChildAdded:Connect(function(child)
	if child:IsA("Model") and child.Name:match("Havy Tank") then
		-- 탱크가 완전히 로드될 때까지 대기
		task.wait(0.5)
		setupTankHealth(child)
	end
end)

print("✅ [TankHealth] 탱크 체력 시스템 로드 완료")
