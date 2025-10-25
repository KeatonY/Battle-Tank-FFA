--[[
	PropFactory.lua
	나무와 바위 프롭 생성 모듈
]]

local PropFactory = {}

-- 나무 생성 (원통 몸통 + 구 잎)
function PropFactory.CreateTree(scale)
	scale = scale or 1

	local tree = Instance.new("Model")
	tree.Name = "Tree"

	-- 나무 몸통 (원통) - Cylinder의 X축이 길이 방향
	local trunk = Instance.new("Part")
	trunk.Name = "Trunk"
	trunk.Shape = Enum.PartType.Cylinder
	trunk.Size = Vector3.new(8 * scale, 1.5 * scale, 1.5 * scale)  -- (높이, 지름, 지름)
	trunk.Material = Enum.Material.Wood
	trunk.Color = Color3.fromRGB(101, 67, 33)
	trunk.Anchored = true
	trunk.CanCollide = true
	trunk.TopSurface = Enum.SurfaceType.Smooth
	trunk.BottomSurface = Enum.SurfaceType.Smooth
	-- Orientation 대신 CFrame으로 회전 (X축을 Y축으로 회전)
	trunk.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90))
	trunk.Parent = tree

	-- 나무 잎 (구)
	local foliage = Instance.new("Part")
	foliage.Name = "Foliage"
	foliage.Shape = Enum.PartType.Ball
	foliage.Size = Vector3.new(6 * scale, 6 * scale, 6 * scale)
	foliage.Material = Enum.Material.Grass
	foliage.Color = Color3.fromRGB(75, 151, 75)
	foliage.Anchored = true
	foliage.CanCollide = false  -- 잎은 통과 가능
	foliage.TopSurface = Enum.SurfaceType.Smooth
	foliage.BottomSurface = Enum.SurfaceType.Smooth
	foliage.Parent = tree

	-- 잎을 몸통 위에 배치 (수직으로 세워진 상태에서 위쪽)
	local trunkHeight = trunk.Size.X  -- 원통의 길이 = 높이
	foliage.CFrame = trunk.CFrame * CFrame.new(0, trunkHeight * 0.5 + 2 * scale, 0)

	-- 잎을 몸통에 Weld로 고정 (Model 이동 시 함께 움직이도록)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = trunk
	weld.Part1 = foliage
	weld.Parent = trunk

	-- PrimaryPart 설정 (위치 계산 기준)
	tree.PrimaryPart = trunk

	return tree
end

-- 바위 생성 (불규칙 스케일 구)
function PropFactory.CreateRock(scale)
	scale = scale or 1

	local rock = Instance.new("Part")
	rock.Name = "Rock"
	rock.Shape = Enum.PartType.Ball

	-- 불규칙한 크기 (x, y, z를 약간씩 다르게)
	local baseSize = 3 * scale
	local randomFactor = Random.new()
	local sizeX = baseSize * (0.8 + randomFactor:NextNumber(0, 0.4))
	local sizeY = baseSize * (0.7 + randomFactor:NextNumber(0, 0.6))
	local sizeZ = baseSize * (0.8 + randomFactor:NextNumber(0, 0.4))

	rock.Size = Vector3.new(sizeX, sizeY, sizeZ)
	rock.Material = Enum.Material.Rock
	rock.Color = Color3.fromRGB(
		randomFactor:NextInteger(80, 120),
		randomFactor:NextInteger(80, 120),
		randomFactor:NextInteger(80, 120)
	)
	rock.Anchored = true
	rock.CanCollide = true
	rock.TopSurface = Enum.SurfaceType.Smooth
	rock.BottomSurface = Enum.SurfaceType.Smooth

	-- 랜덤 회전
	rock.Orientation = Vector3.new(
		randomFactor:NextNumber(0, 360),
		randomFactor:NextNumber(0, 360),
		randomFactor:NextNumber(0, 360)
	)

	return rock
end

-- 프롭을 지형 위에 배치
function PropFactory.PlacePropOnTerrain(prop, position)
	-- 지형 높이 감지
	local terrain = workspace.Terrain
	local region = Region3.new(
		position - Vector3.new(1, 100, 1),
		position + Vector3.new(1, 100, 1)
	)
	region = region:ExpandToGrid(4)

	local materials, sizes = terrain:ReadVoxels(region, 4)
	local size = materials.Size

	-- 가장 높은 지형 찾기
	local highestY = -math.huge
	for x = 1, size.X do
		for z = 1, size.Z do
			for y = size.Y, 1, -1 do
				if materials[x][y][z] ~= Enum.Material.Air then
					local worldY = region.CFrame.Y - region.Size.Y/2 + (y - 0.5) * 4
					if worldY > highestY then
						highestY = worldY
					end
					break
				end
			end
		end
	end

	-- 프롭 배치
	if highestY > -math.huge then
		if prop:IsA("Model") then
			-- 나무 (Model) - 수직으로 세워진 원통
			local trunk = prop.PrimaryPart
			if trunk then
				-- 원통이 수직으로 세워져 있으므로 X축(길이)의 절반이 높이
				local treeHeight = trunk.Size.X / 2

				-- 원래 위치 저장
				local originalTrunkPos = trunk.CFrame.Position
				local foliage = prop:FindFirstChild("Foliage")
				local originalFoliageOffset = nil
				if foliage then
					originalFoliageOffset = foliage.CFrame.Position - originalTrunkPos
				end

				-- 몸통을 새 위치로 이동
				local newTrunkPos = Vector3.new(position.X, highestY + treeHeight, position.Z)
				local currentRotation = trunk.CFrame - trunk.CFrame.Position
				trunk.CFrame = currentRotation + newTrunkPos

				-- 잎도 같은 오프셋으로 이동 (Anchored이므로 수동 이동 필요)
				if foliage and originalFoliageOffset then
					foliage.CFrame = CFrame.new(newTrunkPos + originalFoliageOffset)
				end
			end
		else
			-- 바위 (Part)
			local offset = prop.Size.Y / 2
			prop.CFrame = CFrame.new(position.X, highestY + offset, position.Z) * (prop.CFrame - prop.CFrame.Position)
		end
		return true
	end

	return false
end

return PropFactory
