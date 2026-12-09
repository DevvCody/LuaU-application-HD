-- Opens the custom inventory and changes the display based on what the player presses
-- Cody De La Fleur | Tenkene11
-- Also written before my --!strict era so dont try it

---------Services/Folders
local RepStorage = game:GetService("ReplicatedStorage")
local gui = script.Parent
local SFX = gui.SFX
local StarterGui = game:GetService("StarterGui")
local ToolsFolder = RepStorage:WaitForChild("Tools")
local OreFolder = RepStorage:WaitForChild("Ores")
local UIS  = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local humanoid = player.Character:WaitForChild("Humanoid")
local character = player.Character
local TweenService = game:GetService("TweenService")

-----Event
local InvFunc = RepStorage:WaitForChild("Events"):WaitForChild("InventoryEvents"):WaitForChild("InventoryFunc")
local BackpackErrorFunc = RepStorage.Events.InventoryEvents:WaitForChild("BackpackError")
local BindInvUpdateText = RepStorage.Events.InventoryEvents.BindUpdateInvCountText
local InvUpdateText = RepStorage.Events.InventoryEvents.UpdateInvCountText
--------Stats/Modules
local ORESTATS = require(RepStorage.StatHolders.OreStats)
local OreStatsList = ORESTATS.OreStatsList
local PICKSTATS = require(RepStorage.StatHolders.PickStats)
local PetModule = require(RepStorage.StatHolders.PetModule)

local CurrentBackpack = InvFunc:InvokeServer("Backpack")


-----------Buttons---
local OreInvButton = gui.MainFrame.InventoryContainer.OreInvButton
local ToolInvButton = gui.MainFrame.InventoryContainer.ToolInvButton
local PetsInvButton  = gui.MainFrame.InventoryContainer.PetsInvButton
local CloseButton = gui.MainFrame.CLOSEBUTTON
local EquipButton = gui.MainFrame.EquipButton1
local SideOreInvButton = gui.SideButtons.SideOreInvButton
local SidePetInvButton = gui.SideButtons.SidePetInvButton
local SidePickaxeInvButton = gui.SideButtons.SidePickaxeInvButton

-----------Labels/Frames---
local scrollingFrame = gui.MainFrame:WaitForChild("ScrollingFrame")
local template = scrollingFrame:WaitForChild("Template")
local displayFrame = gui.MainFrame:WaitForChild("DisplayFrame")
local itemPreview = displayFrame:WaitForChild("ItemPreview")
local itemNameLabel = displayFrame.NameFrame.ItemName
local VLText = gui.MainFrame.DisplayFrame.ValueFrame.ItemValue
local NameFrame = gui.MainFrame.DisplayFrame.NameFrame
local ValueFrame = gui.MainFrame.DisplayFrame.ValueFrame
local HotbarSlot1 = gui.HotbarFrame.Slot1
local InventoryText = gui.TextFrame.InventoryText
local currentDisplay = nil
local MoneyText = gui.TextFrame.MoneyText
local MoneyaddText = gui.TextFrame.MoneyAddText
local MoneyFrame = gui.MoneyFrame
local MoneyTemplate = MoneyFrame.MoneyTemplate
local StrokeTemplate = gui.MainFrame.ScrollingFrame.UIStrokeTemplate
---------Frames from other gui
local FullPopUpGUI = StarterGui.InventoryFullPopUp

------------Sounds
local CLICKSOUND = SFX.click
local HOVERSOUND = SFX.hover
local POPIN = SFX.Popin

------------Tween Varaibles
local hoverTweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local unHoverTweenInfo = TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local TweenList = {SidePetInvButton,SideOreInvButton,SidePickaxeInvButton,OreInvButton,ToolInvButton,PetsInvButton} -- list of ui items which need tweens for anims
local SoundList = {SidePetInvButton,SideOreInvButton,SidePickaxeInvButton,CloseButton,OreInvButton,ToolInvButton,PetsInvButton} -- list of buttons which need sounds applied
local AnimTable = {}
---------Globals
local SelectedTool,SelectedOre,EquippedTool = nil,nil,nil
local SelectedPetEquipped : string? = nil -- All of these strings will be UIDs
local SelectedPet : string? = nil -- Except for maybe the tools since they will be unique in the inventory


------Camera and blur 
local WkCam:Camera = workspace.CurrentCamera ::Camera
local Blur:BlurEffect = Instance.new("BlurEffect") :: BlurEffect
Blur.Size = 10
Blur.Parent = WkCam
Blur.Enabled = false



function SetUpSounds() -- Go into sound folder and link each sound to the respective button
	for _, button in pairs(SoundList) do
		LinkButtonSound(button)
	end
end

function LinkButtonSound(button: TextButton | ImageButton) --adding the sounds to the buttons for click and hovers
	button.MouseButton1Click:Connect(function()
		CLICKSOUND:Play()
	end)
	button.MouseEnter:Connect(function()
		HOVERSOUND:Play()
	end)
end

function SetUpButtonAnims(List: {}? | TextButton | ImageButton) -- Doing the same as above but for anims
	
	
	if not List then
		List = TweenList
		
	elseif List:IsA("TextButton") or List:IsA("ImageButton") then
		print("buttons")
		List = {List}
	end
	for _, button in pairs(List) do 
		local inProps = {Size = button.Size + UDim2.new(.16, 0, .04, 0)}
		local outProps = {Size = button.Size}
		print("In for loop)")
		AnimTable[button.Name .. "Hover"] = TweenService:Create(button, hoverTweenInfo, inProps) --enlarging for hover in
		AnimTable[button.Name .. "UnHover"] = TweenService:Create(button, unHoverTweenInfo, outProps) -- returning to normal for hover out
		
		button.MouseEnter:Connect(function()
			AnimTable[button.Name .. "Hover"]:Play()
		end)
		button.MouseLeave:Connect(function()
			AnimTable[button.Name .. "UnHover"]:Play()
		end)
		
	end
end


SetUpSounds()
SetUpButtonAnims() -- Driver functions 

-- This function appears twice. Once here and once in client mining logic
-- If it appears one more time somewhere else I will make a module but for now screw that, it's not that big anyway 
local function CheckInventoryCap(RequestType: "TotalCap" | "CapLeft" | "CurrentFill" ):number

	local backpack = InvFunc:InvokeServer("Backpack")
	--print(backpack)
	if not backpack then 
		warn("Fired backpack error ")
		backpack = BackpackErrorFunc:InvokeServer()
	elseif not backpack["BackpackName"] or not backpack["Capacity"] then
		warn("Fired backpack error ")
		warn(backpack)
		if backpack["Tier"] then
			warn("Fired backpack error with tier ")

			backpack = BackpackErrorFunc:InvokeServer(backpack["Tier"])
		else
			warn("Fired backpack error without tier")

			backpack = BackpackErrorFunc:InvokeServer()
		end
	end

	local ores = InvFunc:InvokeServer("Ore")
	local oresCount = 0
	if RequestType == "TotalCap" then 
		return backpack.Capacity
	elseif RequestType == "CapLeft" then
		--print(ores)
		if ores then 
			for _, ore in pairs(ores) do
				oresCount += 1
			end
			print("Player has " .. oresCount .. " ores In their inventory")
		else
			warn("Player has no ores")
		end
		print("Backpack capacity is: " .. backpack.Capacity)
		print("Ores count is: " .. oresCount)
		local capacity = backpack.Capacity - oresCount
		if capacity < 0 then 
			capacity = 0
			warn("Somehow the player exceeded their current backpack's capacity")
		end
		return capacity
	elseif RequestType == "CurrentFill" then
		if ores then 
			--print(ores)
			for _, ore in pairs(ores) do
				oresCount += 1
			end
			--print("Player has " .. oresCount .. " ores In their inventory")
			return oresCount
		end
		

	end
end



local function UpdateDisplayPanel(itemData,RequestType: "Ore" | "Pick" | "PetInventory")
	if currentDisplay == itemData then 
		displayFrame.Visible = false 
		currentDisplay = nil
		return
	elseif  itemData == nil then
		displayFrame.Visible = false
		currentDisplay = nil
		return
	end
	--print(itemData)

	currentDisplay = itemData
	if not itemData then -- No item is selected, then clear the screen
		displayFrame.Visible = false
		return
	end
	displayFrame.Visible = true
	local baseName = itemData["ItemName"]

	local modifier = itemData["Modifier"]
	if not ORESTATS.ModifierBonuses[modifier] then
		modifier = "Common"
	end
	itemPreview:ClearAllChildren()

	local baseName = itemData["ItemName"]
	if RequestType == "Ore" then
		local Value = RepStorage:WaitForChild("Ores"):FindFirstChild(baseName,true):GetAttribute("Value")
		Value = math.ceil(Value * ORESTATS.ModifierBonuses[modifier])
		Value = Value or 1
		itemNameLabel.Text = modifier .. " " .. baseName
		--print("Value with modifier: " .. Value)
		VLText.Text = tostring(Value)
		itemPreview.Image = ORESTATS.AssetIDs[baseName]
	elseif RequestType == "Pick" then
		--print(baseName)
		itemNameLabel.Text = baseName
		itemPreview.Image = PICKSTATS.AssetIDs[baseName]
	elseif RequestType == "PetInventory" then
		itemPreview.Image = itemData["AssetID"]
		itemNameLabel.Text = itemData["Name"]
	end
end

local function GetInventoryData(RequestType:string) -- Probablyt dont need this can just call the remote function directly
	local Data = InvFunc:InvokeServer(RequestType)
	return Data
end

local function ClearInventoryDisplay()
	for _, child in pairs(scrollingFrame:GetChildren()) do
		if child:IsA("ImageButton") and child.Name ~= "Template" then
			child:Destroy()
		end
	end
end


local function UpdateInventoryDisplay(Data, RequestType: "Ore" | "Pick" | "PetInventory" | "Open")
	

	for _, child in pairs(scrollingFrame:GetChildren()) do
		if child:IsA("ImageButton") and child.Name ~= "Template" then
			child:Destroy()
		end
	end
	
	
	
	if RequestType == "Open" then
		VLText.Visible = false
		EquipButton.Visible = false
		NameFrame.Visible = false
		ValueFrame.Visible= false
		return
		
	end
	
	if RequestType == "PetInventory" then
		VLText.Visible = false
		EquipButton.Visible = false
		NameFrame.Visible = false
		ValueFrame.Visible= false
		warn("Data in Pets drop")
		print(Data["Pets"])
		for UID, pet in pairs(Data["Pets"]) do
			local newbutt = template:Clone()
			newbutt.Name = pet.Name
			newbutt.Visible = true
			local tlab = newbutt:WaitForChild("TextLabel")
			tlab.Text = pet.Name
			newbutt.Parent = scrollingFrame
			newbutt.Image = pet.AssetID
			local strokeClone = StrokeTemplate:Clone()
			strokeClone.Parent = newbutt
			SetUpSounds(newbutt)
			SetUpButtonAnims(newbutt)
			newbutt.MouseEnter:Connect(function()
				HOVERSOUND:Play()
				strokeClone.Enabled = true
				newbutt.BackgroundTransparency = 0.5
			end)
			newbutt.MouseLeave:Connect(function()
				strokeClone.Enabled = false
				newbutt.BackgroundTransparency = 1
			end)
			newbutt.MouseButton1Click:Connect(function()
				CLICKSOUND:Play()
				
				if SelectedPet == UID then
					ClearAllSelections()
				else
					SelectedPet = UID
				end

				print("Player selected ")
				print(pet.Name)

				VLText.Visible = true
				NameFrame.Visible = true
				UpdateDisplayPanel(pet, RequestType)

				for _, child in pairs(scrollingFrame:GetChildren()) do
					if child:IsA("GuiButton") and child.Name ~= "Template" and child ~= newbutt then
						child.BackgroundTransparency = 1
					end
				end
				newbutt.BackgroundTransparency = 1 - newbutt.BackgroundTransparency

			end)
		end
	
	
		local EquippedPets: {[string]: PetModule.Pet} = Data["Equipped"]
		for UID, pet in pairs(EquippedPets) do
			local newbutt = template:Clone()
			newbutt.Name = pet.Name
			newbutt.Visible = true
			local tlab = newbutt:WaitForChild("TextLabel")
			tlab.Text = pet.Name
			newbutt.Parent = scrollingFrame
			newbutt.Image = pet.AssetID
			local strokeClone = StrokeTemplate:Clone()
			strokeClone.Parent = newbutt
			strokeClone.Color = Color3.new(0.121569, 1, 0.0235294)
			strokeClone.Thickness = 2
			SetUpSounds(newbutt)
			SetUpButtonAnims(newbutt)
			newbutt.MouseEnter:Connect(function()
				HOVERSOUND:Play()
				strokeClone.Enabled = true
				newbutt.BackgroundTransparency = 0.5
			end)
			newbutt.MouseLeave:Connect(function()
				strokeClone.Enabled = false
				newbutt.BackgroundTransparency = 1
			end)
			newbutt.MouseButton1Click:Connect(function()
				CLICKSOUND:Play()
				if SelectedPetEquipped == UID then
					ClearAllSelections()
				else
					SelectedPetEquipped = UID
				end
				
				print("Player selected ")
				print(pet.Name)

				VLText.Visible = true
				NameFrame.Visible = true
				UpdateDisplayPanel(pet, RequestType)
				
				for _, child in pairs(scrollingFrame:GetChildren()) do
					if child:IsA("GuiButton") and child.Name ~= "Template" and child ~= newbutt then
						child.BackgroundTransparency = 1
					end
				end
				newbutt.BackgroundTransparency = 1 - newbutt.BackgroundTransparency

			end)
		end
		
	end
	
	
	if RequestType == "Ore" then
		VLText.Visible = false
		EquipButton.Visible = false
		NameFrame.Visible = false
		ValueFrame.Visible= false
		for UID, itemData in pairs(Data) do
			local newbutt = template:Clone()
			newbutt.Name = itemData["ItemName"]
			newbutt.Visible = true
			local tlab = newbutt:WaitForChild("TextLabel")
			tlab.Text = itemData["ItemName"]
			newbutt.Parent = scrollingFrame
			newbutt.Image = ORESTATS.AssetIDs[itemData["ItemName"]]
			print("calling function now")
			local strokeClone = StrokeTemplate:Clone()
			strokeClone.Parent = newbutt
			SetUpSounds(newbutt)
			SetUpButtonAnims(newbutt)
			newbutt.MouseEnter:Connect(function()
				HOVERSOUND:Play()
				strokeClone.Enabled = true
				newbutt.BackgroundTransparency = 0.5

			end)
			newbutt.MouseLeave:Connect(function()
				strokeClone.Enabled = false
				newbutt.BackgroundTransparency = 1


			end)
			newbutt.MouseButton1Click:Connect(function()
				CLICKSOUND:Play()

				if SelectedOre == UID then
					ClearAllSelections()
				else
					SelectedOre = UID
				end
				
				print("Player selected ")
				print(itemData["ItemName"])
				print(itemData["Modifier"])
				print("Base Value: " .. OreStatsList[itemData["ItemName"]]["Value"])
				
				VLText.Visible = true
				ValueFrame.Visible = true
				NameFrame.Visible = true
				UpdateDisplayPanel(itemData, RequestType)
				for _, child in pairs(scrollingFrame:GetChildren()) do
					if child:IsA("GuiButton") and child.Name ~= "Template" and child ~= newbutt then
						child.BackgroundTransparency = 1
					end
				end

				newbutt.BackgroundTransparency = 1 - newbutt.BackgroundTransparency
			end)
		end
	end
	
		
		
	
	if RequestType == "Pick" then
		VLText.Visible = false
		EquipButton.Visible = false
		NameFrame.Visible = false
		ValueFrame.Visible= false
		for UID, itemData in pairs(Data) do
			local newbutt = template:Clone()
			newbutt.Name = itemData["ItemName"]
			newbutt.Visible = true
			local tlab = newbutt:WaitForChild("TextLabel")
			tlab.Text = itemData["ItemName"]
			newbutt.Parent = scrollingFrame
			newbutt.Image = PICKSTATS.AssetIDs[itemData["ItemName"]]
			print("calling function now")
			SetUpSounds(newbutt)
			SetUpButtonAnims(newbutt)
			local strokeClone = StrokeTemplate:Clone()
			strokeClone.Parent = newbutt
			newbutt.MouseEnter:Connect(function()
				HOVERSOUND:Play()
				strokeClone.Enabled = true
				newbutt.BackgroundTransparency = 0.5

			end)
			newbutt.MouseLeave:Connect(function()
				strokeClone.Enabled = false
				newbutt.BackgroundTransparency = 1


			end)
	
			newbutt.MouseButton1Click:Connect(function()
					CLICKSOUND:Play()
				if SelectedTool == itemData["ItemName"] then
					ClearAllSelections()
				else
					SelectedTool = itemData["ItemName"]
				end
				EquipButton.Visible = true
				NameFrame.Visible = true
				print("Player selected ")
				print(itemData["ItemName"])
		
			
				UpdateDisplayPanel(itemData, RequestType)
				for _, child in pairs(scrollingFrame:GetChildren()) do
					if child:IsA("GuiButton") and child.Name ~= "Template" and child ~= newbutt then
						child.BackgroundTransparency = 1
					end
				end
			end)
		end
		
	end
	--if type == "Pets" then
	--	for _, itemData in pairs(Data) do
	
end

--  Listen for changes to the custom attribute instead of the text itself

local function UpdateInventoryText(RequestType: "Backpack" | "Both" | boolean | "First"?)
	local totalCapacity = CheckInventoryCap("TotalCap")
	local currentFill = CheckInventoryCap("CurrentFill")
	InventoryText.Text = currentFill.. "/" .. totalCapacity
	if RequestType == "Backpack" then 
		return 
	elseif RequestType or RequestType == "First" then
		local leaderstats = player:WaitForChild("leaderstats")
		local TargetMoney = leaderstats.Money.Value
		MoneyText.Text = "$" .. string.format("%.0f", TargetMoney)
		return	
	end
	
	MoneyaddText.Visible = true	
	MoneyAnims(20)
	local leaderstats = player:WaitForChild("leaderstats")
	local TargetMoney = leaderstats.Money.Value
	
	-- 1. Grab the starting Money safely from the TextLabel string (e.g., "$150" -> 150)
	-- If the text is empty or broken, default to 0
	local cleanText = MoneyText.Text:gsub("[$%s]", "") -- strips out '$' and empty spaces
	local StartMoney = tonumber(cleanText) or 0
	local addMoney = TargetMoney - StartMoney
	-- 2. Create a temporary NumberValue strictly inside code (it won't clutter your Explorer)
	local tweenValue = Instance.new("NumberValue")
	local tweenValue2 = Instance.new("NumberValue")
	tweenValue.Value = StartMoney
	tweenValue2.Value = addMoney

	-- 3. Every frame the value increments, update the screen text
	local connection = tweenValue.Changed:Connect(function(newValue)
		MoneyText.Text = "$" .. string.format("%.0f", newValue)
		MoneyaddText.Text = "+" .. string.format("%.0f",(addMoney- (newValue - StartMoney))  )
	end)

	-- 4. Setup and play the normal tween on our code-generated value object
	local TweenDuration = 2
	local tweenInfo = TweenInfo.new(TweenDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(tweenValue, tweenInfo, {Value = TargetMoney})

	-- 5. Clean-up: When the animation finishes, disconnect the listener and destroy the temp object
	tween.Completed:Connect(function()
		connection:Disconnect()
		tweenValue:Destroy()
		task.wait(0.5)
		MoneyaddText.Visible = false
	end)

	tween:Play()	
end


function MoneyAnims(copyAmounts:number?)
	MoneyFrame.Visible = true
	copyAmounts = copyAmounts or 1
	local timeAlive = 2
	local tweenInfo = TweenInfo.new(timeAlive, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for i = 1, copyAmounts do
		task.wait(0.1)
		POPIN:Play()
		local clone = MoneyTemplate:Clone()
		clone.Parent = MoneyTemplate.Parent
		clone.Visible = true
		local randomx, randomy = math.random(), math.random()
		clone.Position = UDim2.new(randomx, 0, randomy, 0)
		local cloneTween = TweenService:Create(clone, tweenInfo,{Position = (clone.Position + UDim2.new(0,0, -0.1,0))})
		cloneTween.Completed:Connect(function()
			clone:Destroy()
		end)
		cloneTween:Play()
	end
	
	
end

function ClearAllSelections()
	SelectedTool = nil
	SelectedOre = nil
	SelectedPet = nil
	SelectedPetEquipped = nil
end


-- To Make these funcs modular, just intake strings for ore/tool/inv wahtever and imput that in for the prints and update inv
-- Then call another update function with those inputs

OreInvButton.MouseButton1Click:Connect(function()
	local inputData = GetInventoryData("Ore")
	print("Attempted to fetch data for ores in inventory, got")
	print(inputData)
	UpdateDisplayPanel(nil)
	UpdateInventoryDisplay(inputData, "Ore")	
end)

ToolInvButton.MouseButton1Click:Connect(function()
	local inputData = GetInventoryData("Pick")
	print("Attempted to fetch data for Tools in inventory, got")
	print(inputData)
	UpdateDisplayPanel(nil)
	UpdateInventoryDisplay(inputData, "Pick")	

	
end)
PetsInvButton.MouseButton1Click:Connect(function()
	local inputData: {} = GetInventoryData("PetInventory")
	print("Attempted to fetch data for Pets in inventory, got")
	print(inputData)
	UpdateDisplayPanel(nil)
	UpdateInventoryDisplay(inputData, "PetInventory")	
end)




CloseButton.MouseButton1Click:Connect(function()
	gui.MainFrame.Visible = false
	UpdateDisplayPanel(nil)
	SidePickaxeInvButton.Visible = true
	SideOreInvButton.Visible = true 
	SidePetInvButton.Visible = true
end)


-- This does not equip the tool but puts it in the hotbar to be equipped later
EquipButton.MouseButton1Click:Connect(function()
	if SelectedTool ~= nil then

		local tool = player.Backpack:FindFirstChild(SelectedTool)
		HotbarSlot1.Text = SelectedTool
		return	
	else 
		warn("Player has no Pickaxe selected to equip... How did you click the button?")
	end
	
	if SelectedPet ~= nil then
		--Fire Equip Pet Event to Server, Probably just in Data Storage
	else
		warn("Player has no Pet Selected to Equip")
	end
	if SelectedPetEquipped ~= nil then
		--Fire Unequip Pet Event to server
	else
		warn("Player has no Equipped Pet Selected to Unequip")
		
	end

	
end)

--HOT BAR HERE 	humanoid:EquipTool(tool)


HotbarSlot1.MouseButton1Click:Connect(function()
	if HotbarSlot1.Text == "Empty" then return end
	local tooltext = HotbarSlot1.Text
	local tool = player.Backpack:FindFirstChild(HotbarSlot1.Text)
	if EquippedTool == tooltext then 
		humanoid:UnequipTools()
		EquippedTool = nil
	else
		EquippedTool = tooltext
		humanoid:EquipTool(tool)
	end
	
end)

UIS.InputBegan:Connect(function(input, gameProcessed) -- TODO::UPDATE THE INVENTORY GUI each time it's opened
	if gameProcessed then return end
	
	if input.KeyCode == Enum.KeyCode.U then
		UpdateInventoryDisplay(nil, "Open")
		gui.MainFrame.Visible = not gui.MainFrame.Visible
		SidePickaxeInvButton.Visible = not SidePickaxeInvButton.Visible
		SideOreInvButton.Visible = not SideOreInvButton.Visible
		SidePetInvButton.Visible = not SidePetInvButton.Visible
		CLICKSOUND:Play()
	end

	if input.KeyCode == Enum.KeyCode.One then
		local tool = player.Backpack:FindFirstChild(HotbarSlot1.Text)
		local tooltext = HotbarSlot1.Text
		if EquippedTool == tooltext then 
			humanoid:UnequipTools()
			EquippedTool = nil

		else
			EquippedTool = tooltext
			humanoid:EquipTool(tool)
			
		end

	end
end)


--local function CheckInventoryCap(type: "TotalCap" | "CapLeft" ):number

-- Looks like theres a couple of good ways to cut down on bloat here
-- Too bad Im not doin them
-- But it would be to create a function to swap visibility truths instead of writing it out 4 times each call
SideOreInvButton.MouseButton1Click:Connect(function()
	SidePickaxeInvButton.Visible = not SidePickaxeInvButton.Visible
	SideOreInvButton.Visible = not SideOreInvButton.Visible
	SidePetInvButton.Visible = not SidePetInvButton.Visible
	gui.MainFrame.Visible = not gui.MainFrame.Visible
	local inputData = GetInventoryData("Ore")
	UpdateDisplayPanel(nil)
	UpdateInventoryDisplay(inputData, "Ore")	
end)

SidePickaxeInvButton.MouseButton1Click:Connect(function()
	gui.MainFrame.Visible = not gui.MainFrame.Visible
	SidePickaxeInvButton.Visible = not SidePickaxeInvButton.Visible
	SideOreInvButton.Visible = not SideOreInvButton.Visible
	SidePetInvButton.Visible = not SidePetInvButton.Visible
	local inputData = GetInventoryData("Pick")
	print("Attempted to fetch data for Tools in inventory, got")
	print(inputData)
	UpdateDisplayPanel(nil)
	UpdateInventoryDisplay(inputData, "Pick")	
end)

SidePetInvButton.MouseButton1Click:Connect(function()
	gui.MainFrame.Visible = not gui.MainFrame.Visible
	SidePickaxeInvButton.Visible = not SidePickaxeInvButton.Visible
	SideOreInvButton.Visible = not SideOreInvButton.Visible
	SidePetInvButton.Visible = not SidePetInvButton.Visible
	local inputData : {}? = GetInventoryData("PetInventory")
	print("Attempted to fetch data for Tools in inventory, got")
	print(inputData)
	print(inputData["Pets"])
	UpdateDisplayPanel(nil)
	UpdateInventoryDisplay(inputData, "PetInventory")	
	
	
end)

humanoid.Died:Connect(function()
	InvUpdateText:FireServer("Death")
end)

InvUpdateText.OnClientEvent:Connect(UpdateInventoryText)

BindInvUpdateText.Event:Connect(UpdateInventoryText)

