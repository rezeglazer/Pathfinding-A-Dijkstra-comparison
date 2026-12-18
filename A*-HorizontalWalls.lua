local NODE_LENGTH = 40
local NODE_DISTANCE = 20
local NODE_HEIGHT = 3

local WALL_CHANCE = 50 --Out of 100
local WALL_NODE_LENGTH = 2

local CONNECTION_RADIUS = 100

local add = table.insert
local sqrt = math.sqrt

local isDijkstra = false
local amountOfRaycasts = 0

local walls = {}
local nodes = {}
local temp = {}

local startPart = workspace.Start

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Include
raycastParams.FilterDescendantsInstances = walls

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include
overlapParams.FilterDescendantsInstances = walls

function cleanUp()
	for _, v in pairs(walls) do
		v:Destroy()
	end

	for _, v in pairs(temp) do
		v:Destroy()
	end

	for _, v in pairs(nodes) do
		if v.part == startPart then
			continue
		end

		v.part:Destroy()
	end

	temp = {}
	walls = {}
	nodes = {}

	amountOfRaycasts = 0
end

function roundToTwo(num: number): number
	return math.round(num * 1000) / 1000
end

function isNodeBlocked(node)
	local overlappingParts = workspace:GetPartBoundsInBox(
		node.part.CFrame,
		Vector3.new(10, 10, 10),
		overlapParams
	)

	return #overlappingParts > 0
end

function del(t, value)
	return table.remove(t, table.find(t, value))
end

function reverse_table(path)
	local reversed = {}
	for i = #path, 1, -1 do
		add(reversed, path[i])
	end
	
	return reversed
end

function heuristic(a, b)
	return sqrt((b.x - a.x)^2 + (b.y - a.y)^2 + (b.z - a.z)^2)
end

function visualize(currentNode, neighborNode)
	local dist = heuristic(currentNode, neighborNode)
	
	local visualizer = Instance.new("Part")
	visualizer.Parent = workspace
	visualizer.Anchored = true
	visualizer.Color = Color3.fromRGB(255, 255, 0)
	visualizer.Size = Vector3.new(1, 1, dist)
	visualizer.CFrame = CFrame.lookAt(
		Vector3.new(currentNode.x, currentNode.y, currentNode.z),
		Vector3.new(neighborNode.x, neighborNode.y, neighborNode.z)
	) * CFrame.new(0, 0, -dist/2)
	
	add(temp, visualizer)
	
	return visualizer
end

function getNeighbors(node)
	local neighbors = {}

	for i, neighbor in ipairs(nodes) do
		if neighbor ~= node then
			local distance = heuristic(node, neighbor)
			if distance <= CONNECTION_RADIUS then
				add(neighbors, neighbor)
			end
		end
	end

	return neighbors
end

function getLowestfcost(openset, fcost)
	local lowestNode = 1
	for i = 2, #openset do
		if fcost[openset[i]] < fcost[openset[lowestNode]] then
			lowestNode = i
		end
	end

	return lowestNode
end

function reconstructPath(camefrom, current)
	local path = { current }

	while camefrom[current] do
		current = camefrom[current]
		add(path, current)
	end

	return reverse_table(path)
end

function pathfinding(startNode, endNode)
	local openset = { startNode } --nodes that still havent been calculated
	local explored = {}
	local camefrom = {} --track so far

	local gcost = {} --cheapest cost so far
	local fcost = {} --cheapest estimated cost, g + n = f

	for _, node in pairs(nodes) do
		gcost[node] = 10000
		fcost[node] = 10000
	end	

	gcost[startNode] = 0
	fcost[startNode] = heuristic(startNode, endNode)

	while #openset > 0 do
		local index = getLowestfcost(openset, fcost)
		local current = openset[index]

		if current == endNode then
			return reconstructPath(camefrom, current), explored, fcost[endNode]
		end

		del(openset, current)

		for _, neighbor in ipairs(getNeighbors(current)) do			
			local hCost = heuristic(current, neighbor)
			local accumelatedgcost = gcost[current] + hCost --calculates our old gcost on top of estimated
			
			local raycast = workspace:Raycast(
				current.part.Position, 
				neighbor.part.Position - current.part.Position,
				raycastParams
			)
			
			amountOfRaycasts += 1
			
			--if the fscore is lower than an already calculated path, then
			if accumelatedgcost < gcost[neighbor] and not raycast then
				add(explored, {Node = current, Neighbor = neighbor, dist = hCost})

				camefrom[neighbor] = current --where it came from
				gcost[neighbor] = accumelatedgcost
				fcost[neighbor] = accumelatedgcost
				if not isDijkstra then
					fcost[neighbor] += heuristic(neighbor, endNode)
				end
				
				local found = false
				for _, node in ipairs(openset) do
					if node == neighbor then
						found = true
						break
					end
				end

				if not found then
					add(openset, neighbor)
				end
			end
		end
	end
	
	warn("ERROR")
	
	return nil
end

function generateRandomNodes(n)
	local wallNodesLeft = 0
	local wallPart = nil
	
	for x = 1, NODE_LENGTH do
		for z = 1, NODE_LENGTH do
			--if math.random(1, 100) <= WALL_CHANCE and wallNodesLeft == 0 then
			if z % (x + 1) == 0 and wallNodesLeft == 0 then
				wallNodesLeft = WALL_NODE_LENGTH
				wallNodesLeft -= 1 --Lookb elow
				
				wallPart = Instance.new("Part")
				wallPart.Size = Vector3.new(1, 10, 1)
				wallPart.Position = Vector3.new(x * NODE_DISTANCE, NODE_HEIGHT, z * NODE_DISTANCE)
				wallPart.Color = Color3.new(0, 0, 1)
				wallPart.Parent = workspace
				wallPart.Anchored = true
				
				add(walls, wallPart)
			end
			
			if wallNodesLeft ~= 0 then
				wallPart.Size += Vector3.new(0, 0, NODE_DISTANCE)
				wallPart.Position += Vector3.new(0, 0, NODE_DISTANCE / 2)
				
				wallNodesLeft -= 1
			end
			
			local part = Instance.new("Part")
			part.Size = Vector3.new(1, 1, 1)
			part.Position = Vector3.new(x * NODE_DISTANCE, NODE_HEIGHT, z * NODE_DISTANCE)
			part.Parent = workspace
			part.Anchored = true
			
			add(nodes, {
				x = x * NODE_DISTANCE,
				y = NODE_HEIGHT,
				z = z * NODE_DISTANCE,
				part = part
			})
		end
	end
	
	raycastParams.FilterDescendantsInstances = walls
	overlapParams.FilterDescendantsInstances = walls
end

function visualizePath(path, exploredPath, startNode, endNode)
	for _, data in ipairs(exploredPath) do
		if data.Node ~= startNode and data.Node ~= endNode then
			local currentNode = data.Node
			local neighborNode = data.Neighbor
						
			visualize(currentNode, neighborNode)
		end
	end

	for i = 1, #path - 1 do
		local currentNode = path[i]
		local neighborNode = path[i+1]

		local finalPath = visualize(currentNode, neighborNode)
		finalPath.Color = Color3.fromRGB(255, 0, 0)
		finalPath.Size += Vector3.new(0.5, 0.5, 0)
	end
end

local attempts = 0

while true do
	cleanUp()
	generateRandomNodes(NODE_LENGTH)

	local startNode = {
		x = startPart.Position.X,
		y = startPart.Position.Y,
		z = startPart.Position.Z,
		part = startPart
	}

	add(nodes, startNode)

	local endNode = nodes[NODE_LENGTH * NODE_LENGTH - NODE_LENGTH / 2]	
	endNode.part.Color = Color3.fromRGB(255, 0, 0)
	endNode.part.Size = Vector3.one * 10
	
	--repeat
	--	endNode = nodes[math.random(1, NODE_LENGTH * NODE_LENGTH)]
	--until not isNodeBlocked(endNode)

	local startTime = os.clock()
	local path, exploredPath, fcost = pathfinding(startNode, endNode)
	
	if path then
		attempts += 1
		print(`{isDijkstra and "DIJKSTRA" or "A*"} / ATTEMPT {attempts} / NODES {#nodes} / RAYCASTS {amountOfRaycasts} / TIME {roundToTwo(os.clock() - startTime)} / WALLS {#walls} / NEIGHBORS CHCEKED {#exploredPath} / PATH LENGTH {#path} / PATH LENGTH {#path} / COST {roundToTwo(fcost)}`)

		visualizePath(path, exploredPath, startNode, endNode)		
	else
		warn("No path found!")
		task.wait(4)
	end
	
	if attempts == 10 then
		return
	end
	
	task.wait(1)
end
