--[[
	clearMap.server.lua
	맵을 완전히 초기화하는 스크립트

	사용법:
	1. 이 스크립트의 Enabled를 체크
	2. Play 모드 실행
	3. 모든 맵 요소가 삭제됨
	4. Stop 후 이 스크립트 Enabled를 해제
	5. 다시 Play 하면 깨끗한 맵 생성
]]

-- 기본적으로 비활성화 (실수로 맵 삭제 방지)
if not script.Enabled then
	return
end

print("\n" .. string.rep("=", 50))
print("🗑️ [ClearMap] 맵 초기화 시작")
print(string.rep("=", 50))

-- Terrain 초기화
local terrain = workspace.Terrain
terrain:Clear()
print("✅ Terrain 초기화")

-- Trees 폴더 삭제
local trees = workspace:FindFirstChild("Trees")
if trees then
	trees:Destroy()
	print("✅ Trees 폴더 삭제")
end

-- Rocks 폴더 삭제
local rocks = workspace:FindFirstChild("Rocks")
if rocks then
	rocks:Destroy()
	print("✅ Rocks 폴더 삭제")
end

-- BoundaryWalls 폴더 삭제
local walls = workspace:FindFirstChild("BoundaryWalls")
if walls then
	walls:Destroy()
	print("✅ BoundaryWalls 폴더 삭제")
end

-- SpawnLocation 모두 삭제
local spawnCount = 0
for _, obj in ipairs(workspace:GetChildren()) do
	if obj:IsA("SpawnLocation") then
		obj:Destroy()
		spawnCount = spawnCount + 1
	end
end
if spawnCount > 0 then
	print(string.format("✅ SpawnLocation %d개 삭제", spawnCount))
end

print(string.rep("=", 50))
print("🎉 맵 초기화 완료!")
print("⚠️ 이제 이 스크립트를 비활성화(Enabled=false)하세요")
print(string.rep("=", 50) .. "\n")

-- 자동으로 비활성화
script.Enabled = false
