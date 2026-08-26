inventory_helpers<public>:= module:
    using { entity_module }
    using { /Verse.org/SceneGraph }
    using { /UnrealEngine.com/Itemization }
    using { /Verse.org/Simulation }
    #-Inventory ownership and retrieval
    (Agent : agent).GetInventory<public>(component_type:castable_subtype(inventory_component))<decides><transacts>:component_type = first(Inv : Agent.FindDescendantComponents(component_type)). Inv
    (Agent : agent).GetInventory<public>()<decides><transacts>:inventory_component =  Agent.GetInventory[inventory_component]




    (Item : entity).GetItemAgent<public>()<transacts><decides>:agent = Item.GetComponent[item_component].GetParentInventory[].GetOwningAgent[]


    (Inventory:inventory_component).GetOwningAgent<public>()<transacts><decides>:agent =
        Inventories :=for (Entity : Inventory.Entity.FindAncestorEntitiesWithComponent(inventory_component)){Entity}
        agent[Inventories[Inventories.Length-1].GetParent[]]


    (Item : entity).GetRootInventory<public>()<transacts><decides>: inventory_component =
        var ReturnInventory : inventory_component = Item.GetComponent[item_component].GetParentInventory[]
        for (Inv : Item.FindAncestorComponents(inventory_component)):
            set ReturnInventory = Inv
<#         loop:
            if (Parent := ReturnInventory.Entity.GetParent[].GetComponent[inventory_component]):
                set ReturnInventory = Parent
            else:
                break #>
        return ReturnInventory



    #-Inventory data retrieval
    (Inventory : inventory_component).FindItemSubtypes<public>(Type : castable_concrete_subtype(entity))<transacts>: []entity =
        var Found : []entity = array{}
        for (Item : Inventory.FindItems(),Type[Item]):
            set Found = Found + array{Item}
        return Found
    
    
    (Inventory : inventory_component).AwaitStackChange<public>(Type : castable_concrete_subtype(entity))<suspends> : tuple(int,int) = 
        for (Item : Inventory.GetItems(),Type[Item]):
            return AwaitStackChange(Item)
        loop:
            Result := Inventory.AddItemEvent.Await()
            for (Item : Result.AddedItems,Type[Item]):
                return (0,Item.GetComponent[stackable_component].StackSize or 1)
                #return AwaitStackChange(Item)
        (0,0)
    
    AwaitStackChange<public>(Item : entity)<suspends> : tuple(int,int) = 
        if (Stackable := Item.GetComponent[stackable_component]):
            Result := Stackable.ChangeStackSizeEvent.Await()
            return (Result.PreviousStackSize,Result.CurrentStackSize)
        (0,0)

    (Agent : agent).ClearInventory<public>(Type : subtype(inventory_component)) : void =
        for (Item : Agent.GetInventory[Type].GetItems(),Comp := Item.GetComponent[item_component]):
            if:
                Comp.Drop[]
            then:
                Item.UnParent()

    (Inventory : inventory_component).ClearInventory<public>(Type : subtype(inventory_component)) : void =
        for:
            Inv : Inventory.Entity.FindDescendantComponents(Type)
        do:
            for (Item : Inv.GetItems(),Comp := Item.GetComponent[item_component]):
                if:
                    Comp.Drop[]
                then:
                    Item.UnParent()
            return
    (Entity : entity).GetStackSize<public>()<reads>: int = Entity.GetComponent[stackable_component].StackSize or 1
    (Entity : entity).GetMaxStackSize<public>()<reads>: int = Entity.GetComponent[stackable_component].MaxStackSize? or 1
    (Entity : entity).Take<public>(Amount : int) : int =
        if (Item := Entity.GetComponent[item_component]):
            if (Stackable := Entity.GetComponent[stackable_component]):
                if (Stackable.StackSize > Amount):
                    if:
                        Stackable.Split[Amount]
                    return Stackable.StackSize
            if:#if no stackable remove the item
                Item.Drop[]
            then:
                Entity.UnParent()
                return 0
            else:
                return 1 #If failed return one as the item wasn't taken
        return 0
                

    (Inventory : inventory_component).GetQuantity<public>(ItemType : concrete_subtype(entity)) : int =
        var Quantity : int = 0
        for (Item : Inventory.GetItems(),ItemType[Item]):
            set Quantity += Item.GetComponent[stackable_component].StackSize or 1

        return Quantity


    (Inventory : inventory_component).ConsumeItem<public>(ItemType : concrete_subtype(entity),Quantity : int) : int =
        var Remaining : int = Quantity
        for (Item : Inventory.GetItems(),ItemType[Item]):
            A := Item.GetStackSize()
            set Remaining -= A
            Item.Take(A)
            if (Remaining <= 0):
                return 0
        Remaining


    #-Rarities
    (Rarity : rarity).GetRarityIndex<public>()<transacts> : int = 
        if (1=3):
            5
        else if (legendary_rarity[Rarity]):
            4
        else if (epic_rarity[Rarity]):
            3
        else if (rare_rarity[Rarity]):
            2
        else if (uncommon_rarity[Rarity]):
            1
        else if (common_rarity[Rarity]):
            0
        else:
            4
    (Item : entity).GetRarityIndex<public>()<transacts>: int =
        if (Rarity := Item.GetComponent[rarity_component].Rarity):
            Rarity.GetRarityIndex()
        else:
            4
    
    CommonMessage<localizes> : message = "Common"
    UnCommonMessage<localizes> : message = "Uncommon"
    RareMessage<localizes> : message = "Rare"
    EpicMessage<localizes> : message = "Epic"
    LegendaryMessage<localizes> : message = "Legendary"
    ExoticMessage<localizes> : message = "Exotic"
    MythicMessage<localizes> : message = "Mythic"
    (Rarity : rarity).GetRarityMessage<public>()<transacts> : message =
        case (Rarity.GetRarityIndex()):
            0 => CommonMessage
            1 => UnCommonMessage
            2 => RareMessage
            3 => EpicMessage
            4 => LegendaryMessage
            5 => ExoticMessage
            6 => MythicMessage
            _ => basics.EmptyMessage

inventory_ui<public> := module:
    using { /UnrealEngine.com/Temporary/UI }
    using { /Verse.org/Simulation }
    using { /UnrealEngine.com/Itemization }
    using { /Verse.org/SceneGraph }
    inventory_grid_wrapper := class:
        Inventory : inventory_component
        GetItems() : []entity = Inventory.GetItems()
    
    (Inventory : inventory_component).CreateInventoryGrid<public>(
        Width : int,
        CreateWidget : type{_(:int):stack_box_slot},
        UpdateWidget : type{_(:int,:widget,:widget_visibility):void},
        ClosedEvent : event()
    ) : inventory_grid =
    
        Wrapper := inventory_grid_wrapper:
            Inventory := Inventory
        Grid := inventory_grid:
            Inventory := Inventory
            Width := Width
            GetItems := Wrapper.GetItems
            CreateWidget := CreateWidget
            UpdateWidget := UpdateWidget
            ClosedInventoryEvent := ClosedEvent
    
    
    inventory_grid<public>:= class<internal>(gc3_assets.UI_module.DynamicGridObject):
        Inventory : inventory_component
        GetItems<override>: type{_():[]any}
        CreateWidget<override> : type{_(:int):stack_box_slot}
        UpdateWidget<override> : type{_(:int,:widget,:widget_visibility):void}
        ClosedInventoryEvent : event()
        Create<override>(InitialSlots : []stack_box_slot) : widget =
            spawn:
                UpdateInventory()
            (super:)Create(InitialSlots)
    
    
        UpdateInventory()<suspends> : void =
            race:
                ClosedInventoryEvent.Await()
                loop:
                    race:
                        Inventory.RemoveItemEvent.Await()
                        Inventory.AddItemEvent.Await()
                    Sleep(0.0)
                    Update()


    no_space_add_error := class(add_item_error){}

    generic_inventory_component := class(inventory_component):
        @editable var MaxSlots : ?int = false
        SetSlots(New : ?int) : void =
            if (New = MaxSlots){return}
            if (Slots := New?):
        OnReceive<override>(SceneEvent:scene_event):logic =
            if (FindInv := find_inventory_event[SceneEvent]):
                FindSceneEvent(FindInv)
                true
            else if (AddEvent := add_item_query_event[SceneEvent]):
                AddItemSceneEvent(AddEvent)
                true
            else if (RemoveEvent := remove_item_query_event[SceneEvent]):
                RemoveItemSceneEvent(RemoveEvent)
                true
            else:
                false

            
        CalculatePriority<public>(FindEvent : find_inventory_event) : float = 1.0
        CanFitItem<public>(Item : item_component)<transacts><decides>: void =
            if (Slots := MaxSlots?):
                GetItems().Length <= Slots


        MakeInventorySpace<public>(Item : item_component) : logic =
            if (GetItems().Find[Item.Entity]){return true}#Item already in inventory
            if (CanFitItem[Item]){return true} #No need for any item to be removed
            Equipped := GetEquippedItems()
            if (EquippedItem := Equipped[0].GetComponent[item_component].Drop[]):
                return true #Was able to drop item to allow other item to fit
            else:
                return false #Unable to make space for the other item


        FindSceneEvent<public>(FindEvent : find_inventory_event) : void = 
            Priority := CalculatePriority(FindEvent)
            if (Priority < FindEvent.ChosenInventoryPriority){return}
            Result := MakeInventorySpace(FindEvent.ItemComponent)
            if (Result?):
                set FindEvent.ChosenInventory = option{Self}
                set FindEvent.ChosenInventoryPriority = Priority


        AddItemSceneEvent<public>(AddEvent : add_item_query_event) : void = 
            Result := MakeInventorySpace(AddEvent.Item)
            if (Result?):
                if (Mesh := AddEvent.Item.Entity.GetComponent[mesh_component]){Mesh.Disable()}
                if (VFX := AddEvent.Item.Entity.GetComponent[particle_system_component]){VFX.Disable()}
            else:
                AddEvent.AddError(no_space_add_error{})
        RemoveItemSceneEvent<public>(RemoveEvent : remove_item_query_event) : void = 
            if (Mesh := RemoveEvent.Item.Entity.GetComponent[mesh_component]){Mesh.Enable()}
            if (VFX := RemoveEvent.Item.Entity.GetComponent[particle_system_component]){VFX.Enable()}