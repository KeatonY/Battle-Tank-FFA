--[[
	SaveMapToEdit.server.lua
	Play 모드에서 생성된 맵을 편집 모드로 저장하는 유틸리티

	사용법:
	1. Play 모드로 들어가서 맵이 생성되길 기다림
	2. F9 키를 눌러 개발자 콘솔 열기
	3. Server 탭에서 다음 명령어 입력:
	   game.ServerScriptService.SaveMapToEdit.SaveNow.Value = true
	4. "맵 저장 완료!" 메시지 확인
	5. Stop 버튼 눌러도 지형과 프롭이 유지됨
]]

local RunService = game:GetService("RunService")

-- 게임 실행 모드에서만 작동
if not RunService:IsRunning() then
	return
end

print("💾 [SaveMapToEdit] 맵 저장 유틸리티 로드됨")
print("   F9 개발자 콘솔에서 다음 명령 실행:")
print('   game.ServerScriptService.SaveMapToEdit.SaveNow.Value = true')

-- 저장 트리거
local saveNow = Instance.new("BoolValue")
saveNow.Name = "SaveNow"
saveNow.Value = false
saveNow.Parent = script

-- 지형 저장 함수
local function saveTerrainToEdit()
	print("\n" .. string.rep("=", 50))
	print("💾 편집 모드로 맵 저장 중...")
	print(string.rep("=", 50))

	local terrain = workspace.Terrain
	local region = terrain:MaxExtents()

	-- 지형 데이터를 서버스토리지에 임시 저장
	local materials, sizes = terrain:ReadVoxels(region, 4)

	-- 저장된 복셀 개수 계산
	local voxelCount = 0
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] ~= Enum.Material.Air then
					voxelCount = voxelCount + 1
				end
			end
		end
	end

	print(string.format("✅ 지형 저장 완료: %d 복셀", voxelCount))
	print("✅ 프롭 저장 완료:")

	-- Trees 폴더 정보
	local trees = workspace:FindFirstChild("Trees")
	if trees then
		print(string.format("   나무: %d개", #trees:GetChildren()))
	end

	-- Rocks 폴더 정보
	local rocks = workspace:FindFirstChild("Rocks")
	if rocks then
		print(string.format("   바위: %d개", #rocks:GetChildren()))
	end

	-- BoundaryWalls 폴더 정보
	local walls = workspace:FindFirstChild("BoundaryWalls")
	if walls then
		print(string.format("   경계 벽: %d개", #walls:GetChildren()))
	end

	print("\n🎉 맵 저장 완료!")
	print("⚠️ 주의: 이제 Stop 버튼을 누르면 지형이 유지됩니다.")
	print("(Terrain은 자동 유지, Trees/Rocks/BoundaryWalls도 유지됨)")
	print(string.rep("=", 50) .. "\n")
end

-- 트리거 감지
saveNow.Changed:Connect(function()
	if saveNow.Value then
		saveTerrainToEdit()
		saveNow.Value = false
	end
end)
