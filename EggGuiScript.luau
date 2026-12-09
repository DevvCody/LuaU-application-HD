--!strict
--!native
-- Quick script to find the distance between the player and the ui
--[[
This feature is currently WIP at the time of writing
In order to avoid running a bunch of runservice calculations every heartbeat for EVERY egg on the server
This will listen for an event from the location handler, so when the player is in Area n, only the eggs from area n will activate
It will spawn a task/coroutine which will then run the distance check. So there should be <5 eggs listening for distance at any one time
This can be streamlined further to only check once per area and then do an if statement for each egg so the there is only one loop at a time
However Im going to check 10 times per second so that probably wont be an issue
I dont think that will be a significant performance enhancer and I doubt it would be something thats even noticed
]]
-- Cody De La Fleur | Tenkene11 7/7/26
--Local script


--------Services
local Players = game:GetService("Players")
local LocalPlayer:Player = Players.LocalPlayer :: Player
local LocalPlayerGui:PlayerGui = LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
local LocalPlayerGuiList:Folder = LocalPlayerGui:WaitForChild("EggGuiList") :: Folder
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local LocationEvent:RemoteEvent= RS.Events.Miscellaneous.LocationRemote
local StarterGui = game:GetService("StarterGui")
local InGameEggs:Folder = workspace.EggMasterList
local EggGuiList:Folder = StarterGui.EggGuiList
local UIS = game:GetService("UserInputService")
local TableUtils = require(RS.Modules.TableUtils)
------Events 
local AutoDeleteUpdate:RemoteEvent = RS.Events.PetEvents.AutoDeleteUpdate
local EggPurchaseRFunc:RemoteFunction = RS.Events.PetEvents.EggPurchase
-----Connection Variables
local keyboardConnection:RBXScriptConnection?

------gui and elements
local guiTemplate:BillboardGui = StarterGui.EggBillboard
local originalSize:UDim2 = guiTemplate.Size :: UDim2

------Tween Elements
local TweenInfo:TweenInfo = TweenInfo.new(0.15, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)

-----config globals
local MAX_DISTANCE:number = 15 -- Distance the player CHARACTER has to be
local INTERVAL:number = 0.1
local ThisArea:boolean

---- Task/thread variable
local AreaTask:thread? = nil

----- Globals directly important for the loop/distance check
--local OriginPart:MeshPart? = InGameEggs:WaitForChild("Area1"):WaitForChild("AdvancedEgg"):WaitForChild("Egg") :: MeshPart
local character:BasePart? = LocalPlayer.Character::BasePart?
local rootPart:BasePart? 
local guiTable: {[string]:BillboardGui} = {}
local currentArea:string
local TrackingParts: {[string]:BasePart} = {}

-- Initializing rootpart variable to conform to strict flag
if character then
	if character:FindFirstChild("HumanoidRootPart") then
		rootPart = character:WaitForChild("HumanoidRootPart") :: BasePart
	else rootPart = nil
	end
end
--if not OriginPart:IsA("BasePart") then
--	warn("Origin is not a base part")
--	local temp:any = OriginPart
--	OriginPart = OriginPart.Parent
--	if not OriginPart:IsA("BasePart") then
--		OriginPart = temp
--	end -- Probbaly should error here or do something other than this abortion
--	-- I sure hope I dont mess this up and put it somewhere bad in the future!
	
--end

LocationEvent.OnClientEvent:Connect(function(area:string?) -- Listening for when the player changes location from location manager
	--warn("Location recieved in local script")
	print(area)
	if area and UpdateTrackingParts(area) then -- If the player is in a valid area
		currentArea = area
		GetGuisByArea(area)
		ListeningForDistance(area)
	else
		CancelLocalThread(AreaTask)
	end
end)


LocalPlayer.CharacterAdded:Connect(function() -- init on player spawn
	if not character then 
		warn("Failed at character check")
		return
	end

	if not character:WaitForChild("HumanoidRootPart") then -- I am sad this will not satisfy --!strict :()
		warn("Failed at HRP check")
		return
	end
	rootPart = character:WaitForChild("HumanoidRootPart") ::BasePart?
	GetGuisByArea(currentArea)

end)

function UpdateTrackingParts(areaName:string) : boolean
	if not areaName then 
		warn("Area name is nil")	
		return	 false
	end
	local AreaFolder:Folder? = InGameEggs:FindFirstChild(areaName) :: Folder? -- Getting list of eggs for area player is in
	if not AreaFolder then 
		warn("Failed to find area folder")
		return false
	end

	for _, child in AreaFolder:GetChildren() do -- Create the list of eggs readable here
		if child:IsA("Model") then
			local part:BasePart? = child:FindFirstChild("Egg") :: BasePart?
			if not part then continue
			else
				TrackingParts[child.Name] = part
			end
		end
	end
	print(TrackingParts)
	
	
	return true
	
	
	
	
	
end

--Some function names are self explanatory
function CancelLocalThread(Thread:thread?)
	if Thread then
		task.cancel(Thread)
		Thread = nil	
		print("Canceled Thread")
	else 
		warn("Thread passed was nil")
	end
end

function OpenGUIwithAnim(currentGui:BillboardGui)
	local OpeningTween:Tween = TweenService:Create(currentGui, TweenInfo, {Size = originalSize})
	currentGui.Size = UDim2.new(0,0,0,0)
	currentGui.Enabled = true
	OpeningTween:Play()	
	OpeningTween.Completed:Connect(function()
		OpeningTween:Destroy()
	end)
end


function CloseGUIwithAnim(currentGui:BillboardGui)
	local ClosingTween:Tween = TweenService:Create(currentGui, TweenInfo, {Size = UDim2.new(0,0,0,0)})
	ClosingTween:Play()
	ClosingTween.Completed:Connect(function()
	currentGui.Enabled = false
	ClosingTween:Destroy()		
	end)
end

--local guiTable: {[string]:BillboardGui} -- table syntax
function GetGuisByArea(areaName:string) -- access the guis for the eggs in that area to be able to open and close them
	if not areaName then 
		warn("Area name is nil")
		return
	end
	local PlayerGuiList:Folder? = LocalPlayerGuiList:FindFirstChild(areaName) ::Folder?
	if not PlayerGuiList then 
		warn("Failed to find gui list")
		return
	end
	table.clear(guiTable)
	for _, gui in PlayerGuiList:GetChildren() do
		print("For1")
		if gui:IsA("BillboardGui") then
			print("if1")
			if gui  and gui.Name then 
				print("if2")
				guiTable[areaName .. "_" .. gui.Name] = gui
				local Frame = gui:FindFirstChild("Frame") :: Frame
				for _, button:ImageButton in Frame :GetChildren() do
					print("For2")
					if not button:IsA("ImageButton") then
						continue
					end
					
					print("Button function")
					print(button.Name)
					button.MouseButton1Click:Connect(function()
						print("Button pressed")
						local XOut:ImageLabel = button:FindFirstChild("XOut") :: ImageLabel
						XOut.Visible = not XOut.Visible
						local PetName:string = button.Name
						AutoDeleteUpdate:FireServer(PetName)
					end)
				end		
			end
		end
	end
	print(guiTable)
end

function EnableCurrentGuis()
	for _, gui:BillboardGui in guiTable do
		if gui.Enabled == false then
		OpenGUIwithAnim(gui)
		end
		
	end
end

function DisableCurrentGuis()
	for _, gui:BillboardGui in guiTable do
		CloseGUIwithAnim(gui)
	end
end


function ExclusiveOpenGUIwithAnim(mainGui:BillboardGui) -- Opening only one, name is so there is no overlap, and this func cannot be overloaded
	for _, gui:BillboardGui in guiTable do
		if gui ~= mainGui then
		CloseGUIwithAnim(gui)
		end
		
	end
	OpenGUIwithAnim(mainGui)
	
	
end


--guiTable.ActivateAll = function(self)
--	for _, gui:BillboardGui in pairs(self) do
--		if not gui.Enabled then
--		OpenGUIwithAnim(gui)
--		end
--	end
--end :: any
function ListeningForDistance(area:string)
	AreaTask = task.spawn(function()
		warn("Staring area task")
		while true do -- I usually dont like using while true but it should be fine in this context since this task will get deleted 
			task.wait(INTERVAL)

			--local rootPart:BasePart? = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not rootPart or not TrackingParts then continue end 
			local distances: {[BillboardGui]:number} = {}-- The gui and the distance to player
			for _, part:BasePart in TrackingParts do
				local position:Vector3 = part.Position
				local distance:number = (position - (rootPart::BasePart).Position).Magnitude
				local partGui:BillboardGui = guiTable[area .. "_" .. (part.Parent::Model).Name]
				--print(partGui)
				if partGui then
					distances[partGui::BillboardGui] = distance::number
				end
				
			end
			
			local lowGui:BillboardGui?, lowDistance:number? = TableUtils.GetLowestValue(distances)
				
			if lowDistance and lowDistance <= MAX_DISTANCE and lowGui then
				if not keyboardConnection then
					keyboardConnection = UIS.InputBegan:Connect(function(input, gameProcessed)
					if gameProcessed then return end
						if not (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.T) then return end
						-- Need to make it so only one gui is open at a time
						-- then track which one that is so we can use the keybinds to send to the server
						local Success:BoolValue, reason:string? = EggPurchaseRFunc:InvokeServer(lowGui.Adornee, input, currentArea)
						if not Success then 
							warn("Error in attempt to purchase Egg")
							warn(reason)
						end

					end)
				end
				if lowGui and lowGui.Enabled == false then
					ExclusiveOpenGUIwithAnim(lowGui)
					
				end
			else
				warn("Error in finding either distance or gui in While loop")
			end
			
				
				--EnableCurrentGuis()
			if lowDistance and lowDistance >= MAX_DISTANCE then
				if keyboardConnection then
					(keyboardConnection::RBXScriptConnection):Disconnect()
					keyboardConnection = nil
				end
				--DisableCurrentGuis()
				if lowGui and lowGui.Enabled == true then
					CloseGUIwithAnim(lowGui)
				end
				
			


			end
		end
	end)
end