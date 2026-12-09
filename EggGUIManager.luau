--!strict

--[[
GUi manager for eggs in each area
this script will: 
initialize each egg based on the petModule lists
Handle player events for purchasing 
	-Money checking
	-Inventory space
	-

Cody De La Fleur, Tenkene11
]]


--------Services and Modules
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SStg = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local PetModule = require(RS.StatHolders.PetModule)
local EggGuiTemplate = game.StarterGui.EggBillboard
local EggButtonTemplate:ImageButton = EggGuiTemplate.Frame.Template
----------Folders
local EggList:Folder = workspace.EggMasterList 
local EggGuiList:Folder = StarterGui.EggGuiList
---------Events/funcs
local EggPurchase :RemoteFunction = RS.Events.PetEvents.EggPurchase
local AutoDeleteUpdate:RemoteEvent = RS.Events.PetEvents.AutoDeleteUpdate
local PetInvCapLeft:BindableFunction = RS.Events.InventoryEvents.PetInvCapLeft
local ItemAdded:BindableEvent = SStg.Bindables.ItemAdded
local UpdateMoneyText:RemoteEvent = RS.Events.InventoryEvents.UpdateInvCountText
-------Booleans
local Initialized:boolean = false

-------Global Table
local AutoDeletePets: {[Player]: {string}} = {}

-- Init function to set up the GUIs of each egg according to the egglists in the egg module holding areas and data
if not Initialized then 
	Initialized = true	
	for _, Area in ipairs(EggList:GetChildren()) do  -- standard index
		if not Area:IsA("Folder") then 
			continue			
		end
		local Areaname:string = Area.Name
		local AreaGuiFolder:Folder = StarterGui.EggGuiList:FindFirstChild(Areaname)::Folder
		if not AreaGuiFolder then
			warn("GUI List folder not found in starterGui when Initializing")
			continue
		end
		for _, Egg in ipairs(Area:GetChildren()) do -- Getting/assigning children
			print("Searching for eggname of ")
			print(Areaname .. "_" .. Egg.Name)
			local contents: {PetModule.Eggtuple}? = PetModule.GetEgg((Areaname .. "_" .. Egg.Name))
			if not contents then
				warn("Failed to find egg contents")
				continue
			end
			local clonedGui:BillboardGui = EggGuiTemplate:Clone()
			clonedGui.Parent = AreaGuiFolder
			clonedGui.Adornee = Egg
			clonedGui.AlwaysOnTop = true
			clonedGui.Name = Egg.Name
			for _, EggContent in ipairs(contents) do
				local Name:string = EggContent.Name
				local Pet:PetModule.Pet? = PetModule.GetPet(Name)
				if not Pet then
					warn("Failed to find pet")
					continue
				end
				local newbutt :ImageButton = EggButtonTemplate:Clone() 
				newbutt.Parent = clonedGui:WaitForChild("Frame") 
				newbutt.Name = Name
				local nameLabel = newbutt:WaitForChild("NameLabel") :: TextLabel
				print("Information from initializer")
				print(Name)
				nameLabel.Text = Name
				newbutt.Visible = true
				if Pet.AssetID == "" or Pet.AssetID == nil then
					Pet.AssetID = PetModule.DEFAULT_ASSET_ID
				end
				newbutt.Image = Pet.AssetID


			end
		end		
	end
end

-- When players check a pet to auto delete, for low rarities and auto opening 
-- Pulls from a list created from a seperate gui script
AutoDeleteUpdate.OnServerEvent:Connect(function(player:Player, PetName:string) 
	if not AutoDeletePets[player] then
		AutoDeletePets[player] = {}
	end
	if table.find(AutoDeletePets[player], PetName) then
		table.remove(AutoDeletePets[player], table.find(AutoDeletePets[player], PetName))
		return
	end
	local playerList = AutoDeletePets[player] :: {string}
	
	table.insert(playerList, PetName)
	print(AutoDeletePets)
	
end)


EggPurchase.OnServerInvoke = function(player:Player, Egg:Model, input:Enum.KeyCode, area:string) : (boolean, string?)
	-- Check player's money and How much this egg costs
	-- Check pet storage capacity
	-- Call PetModule and get the reward from the egg
	-- Send the reward to the player
	-- Update their stats
	print("Event recieved")
	local EggName:string = (area .. "_" .. Egg.Name)
	local EggPrice:number? = PetModule.CheckPrice(EggName)
	
	
	local playerMoney:IntValue = player:WaitForChild("leaderstats"):WaitForChild("Money") :: IntValue
	if not playerMoney or not EggPrice then
		return false, ("Failed to find player money or egg price")
	end
	print("1")
	if playerMoney.Value < EggPrice then 
		return false, ("Player doesn't have enough money to purchase this product")
		-- Fire a prompt here to ask the player to buy money
	end
	print("2")

	--local Capleft:number? = PetInvCapLeft:Invoke(player, "CapLeft")
	if PetInvCapLeft:Invoke(player, "CapLeft") <= 0 then
		return false, ("Player's pet inventory is full")
		-- Prompt player to buy an inventory increase gamepass
	end
	print("3") -- Stage checks for debug

	--function PetModule.RollPet(EggName:string, LuckStat:number?) :Pet?
	playerMoney.Value -= EggPrice
	
	local PetReward:PetModule.Pet? = PetModule.RollPet(EggName)
	if not PetReward then
		return false, ("Failed to roll pet")
	end
	print("Pet rolled successfully, player recieved")
	print(PetReward.Name)
	ItemAdded:Fire(player, PetReward.Name, "Pet") 
	UpdateMoneyText:FireClient(player, true)
	--Firing inventory update events for the datastorage/datamanager scripts to update in server inventory
	return true, nil
	
	
	
	
end


