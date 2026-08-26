using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Fortnite.com/Characters }
using { /Fortnite.com/Game }

using { /Fortnite.com/Playspaces }

using { /UnrealEngine.com/Itemization }
using { inventory_helpers }
temp_agent_component := class(item_component):
    OnReceive<override>(SceneEvent:scene_event):logic =
        if (ChangeInv := change_inventory_result[SceneEvent],not ChangeInv.CurrentInventory?): #Stop from being able to drop this item
            return true

        (super:)OnReceive(SceneEvent)

simulating_agent := class(entity){}
(InEntity : entity).GetSimulatingAgent<public>() :entity =  #Create a "fake" agent to use to apply components to a proxy agent that does simulate
    if:
        Agent := InEntity.FindAgent[]
        Inventory := Agent.GetInventory[]
    then:
        return := first{
            Item : Inventory.FindItems(temp_agent_component)
            entity[Item]
        } or block{

            Item := simulating_agent{}
            ItemComp := temp_agent_component{Entity:=Item}
            Item.AddComponents(array{ItemComp})
            Inventory.AddItemDistribute(Item)
            Item

        }
    else:
        return InEntity

#Temp- simulating entity
(InEntity : entity).FindSimulatingEntity<public>()<transacts> : entity =
    InEntity.FindSimulatingAgent[] or InEntity
(InEntity : entity).FindSimulatingAgent<public>()<transacts><decides> : simulating_agent =
    simulating_agent[InEntity] or
    first{Item : InEntity.FindAgent[].GetInventory[].FindItems(temp_agent_component) 
        simulating_agent[Item]
    }

#Jank for if you dont want to retrieve the Simulating agent or fort_character
(InEntity : entity).FindComponent(component_type : castable_subtype(component))<transacts><decides>: component_type =
    if:
        Agent := InEntity.FindAgent[]
    then:
        Agent.FindSimulatingAgent[].GetComponent[component_type] or Agent.GetComponent[component_type] or Agent.GetFortCharacter[].GetEntity[].GetComponent[component_type]
    else:
        InEntity.GetComponent[component_type]

#FortCharacter
(InEntity : entity).FindFortCharacter<public>()<transacts><decides> : fort_character =
    agent[InEntity].GetFortCharacter[] or
    InEntity.FindAgent[].GetFortCharacter[]

(InEntity : entity).FindFortCharacterEntity<public>()<transacts> : entity =
    InEntity.FindFortCharacter[].GetEntity[] or InEntity

#Agent
(InEntity : entity).FindAgent<public>()<transacts><decides> : agent = 
    agent[InEntity] or
    InEntity.GetComponent[possessable_component].Agent? or 
    #Temp if calling FindAgent from temp simulating agent
    first{
        Agent : InEntity.FindAncestorEntities(agent)
        agent[Agent]
    }

(InEntity : entity).GetControllerEntity<public>()<transacts>: entity =
    #Used for finding the entity that would be controlling the entities actions
    #like player controller, but if it does not have a controller return the target entity so that becomes the target
    InEntity.FindAgent[] or
    InEntity


#HideShow actions
#Not limited to fort character but there is some fluff to allow them to currently work with fort characters
#until we can SetPresentable on fort_character
(InEntity : entity).Hide<public>() : void =
    if (FortChar := InEntity.FindFortCharacter[]):
        FortChar.Hide()
    else:
        InEntity.SetPresentableToPlayers(T : ?[]player = option{array{}})

(InEntity : entity).Show<public>() : void =
    if (FortChar := InEntity.FindFortCharacter[]):
        FortChar.Show()
    else:
        InEntity.SetPresentableToPlayers(T : ?[]player =false)
    


#for putting a entity in stasis if you don't want to manually find fort_character and managing their stasis
(InEntity : entity).EnterStasis<public>(Args : stasis_args) : void =
    if (FortChar := InEntity.FindFortCharacter[]):
        FortChar.PutInStasis(Args)

(InEntity : entity).ExitStasis<public>() : void =
    if (FortChar := InEntity.FindFortCharacter[]):
        FortChar.ReleaseFromStasis()

    
#Damage and healing
(InEntity : entity).Damage<public>(Amount : float,?MaybeInstigator :?entity= false,?Causer :?game_action_causer= false) : logic =
    if (FortChar := InEntity.FindFortCharacter[],FortChar.IsVulnerable[]):
        FortChar.Damage(Amount)
        return true
    false

(InEntity : entity).Heal<public>(Amount : float,?MaybeInstigator :?entity= false,?Causer :?game_action_causer= false) : logic =
    if (FortChar := InEntity.FindFortCharacter[]):
        FortChar.Heal(Amount)
        return true
    false

