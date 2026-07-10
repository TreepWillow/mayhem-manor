# mayhem-manor
video game project about shared possession of a body to escape a mansion



Potential Audio:
- In Game (after 1min 50sec): https://open.spotify.com/track/6d0zWgQhrbsEbuFVIFMO5I
- Menu (before 1min), In Game (after 1min): https://open.spotify.com/track/4TF9SLtBiy4hA1CeE0SyI5


References
- Getting started with Multiplayer godot:
    - Steam: https://www.youtube.com/watch?v=rQ9mDxvuoeA
    - High Level Multiplayer: https://www.youtube.com/watch?v=YnfsyZJRsL8
    
- Getting started with godot
    - Tutorial Playlist: https://www.youtube.com/watch?v=q7wlSvt0JIc&list=PL4cUxeGkcC9iHCXBpxbdsOByZ55Ez4bgF





Game Design Document:

## **1. High-Level Overview (Pitch Section)**

### **Game Title**

- Mayhem Manor

### **Game Concept / Elevator Pitch**

- An 2-8 player King Of The Hill style party game about ghosts fighting for control over a body to escape a haunted manor. Players trigger traps on each other to have a turn of avoiding traps and winning.

### **Genre**

- Multiplayer Party game, Fast paced fun, Haunted Mansion, Trapper death run

### **Target Platform(s)**

- PC and Console    

### **Target Audience**

- Casually Competitive for everyone

### **Unique Selling Points (USP)**

- A fast paced King Of The Hill style trap triggering game
- Haunted Manor Theme

## **2. Core Gameplay**

### **Core Gameplay Loop**

1. Move to object
2. Possess object
3. Wait
4. Trigger Object Ability
5. Take Control of Body
6. Dodge Ghost Possessed Objects
7. Collect Memory Fragments
8. Leave house with control of body
9. Win

### **Player Goals**

- Short-term: Take Control of the Body by Triggering Possessed Objects

- Long-term: Collect all of your memory fragments around the house

### **Controls / Input**

- Keyboard & mouse
	- Space: Dodge/Possess Ability
	- Left Click: Primary Ability
	- Right Click: Secondary Ability
	- WASD/ARROW_KEYS: Movement


- Controller
	- X: Primary Ability
	- Y: Secondary Ability
	- A: Dodge/Possess
	- Joy Stick: Movement

## **3. Game Mechanics**

### **Player Mechanics**
Dependent on the players current State
- ([[Body]]): When the player is the body
- ([[Ghost]]): When the player is a ghost
- (Possessing): When the player is possessing an object

Player Actions
- Movement
	- ([[Body]]) Can walk around the map
	- ([[Ghost]]) Can walk around the map
	- ([[Possessing Object]]) ([[Ghost]]) Cannot walk around the map
    
- Abilities / Skills
	- ([[Body]]) Can Dodge [[Object]] Triggers and Use [[Body Roles]] Abilities
	- ([[Ghost]]) Can Possess closest [[Object]] and Use [[Ghost Roles]] Abilities
	- ([[Possessing Object]]) ([[Ghost]]) Can Trigger Ability of Possessed [[Object]]
    
- [[Sanity]] Bar
	- Determines how long the player can control the [[Body]]

### **Failure & Success Conditions**

- Classic Mode: Once a player has collected all of their memory fragments and leave the house with control of the body they win and the rest of the players lose
- Other game modes have different conditions

## **4. Story & Narrative

### **Story Summary**

- A Human walks into a Large decrepit manor as part of a dare and ends up becoming possessed by the ghosts that live inside. The ghosts are trying to escape the manor by collecting all of their memory fragments and then leaving the house. They do so by possessing the body of the human and going around the house to collect the memory fragments and then walking to the front door.


## **5. Level Design**

### **Map Structure**

- [[Memory Fragments]] are placed around the map.
- The map has rooms, hallways, and everything a manor would have.
- There is only one floor unless we have teleporting hallways for getting to another floor.
- Each room has objects in it based on the type of room it is
### **Environmental Mechanics**

- Around the house are objects that the ghosts can possess and use

## **6. Art & Visual Style**

### **Art Style**

- 2D top down OR slightly angled top down 3
- Haunted mansion
- The art style is smooth or Pixel 

### **UI / HUD**

- In Game
	- [[Sanity]] Bar on the top of the screen, current body indicator, and indicator on who will be the next body (majority damage dealt and proximity check)
	- Ability options in bottom right corner of screen. Cool downs and names and key bind (hover over to get descriptions box to appear). Will be a box that goes grey when used and slowly fills up when recharging the cool down.
		- Dodge ([[Body]]) /Possess ([[Ghost]])
		- Primary Ability
		- Secondary Ability
    
- Menus
	- Main Menu
		- Player Name/Color Choice
		- Lobby Create and Join
			- Create
			- Join
				- List of Lobbies
		- Options Button
	- Lobby Menu
		- Map Selection
		- Role Selections //This might be put into Main Menu
			- [[Body Roles]]
			- [[Ghost Roles]]
		- Ready Up Button
		- Play
	- Pause Menu
			- Exit to Main Menu
			- Options
				- Sounds
				- Visuals
				- Graphics


## **7. Audio Design**

### **Music**

- Style and mood: Haunted Mansion fast spooky music

### **Sound Effects**

- Action Sounds
	- Possessing an object
	- Transferring control of the body
	- Dealing [[Sanity]] damage to the body
	- Walking around
	- Activating Primary and Secondary Abilities
	- Menu buttons
	- etc...

## **8. Technical Design**

### **Game Engine**

- Godot

### **Platform Requirements**

- Minimum specs
	- Unknown
    
- Performance targets (FPS, resolution)
	- Unknown

### **Tools & Middleware**

- Physics
	- Unknown
    
- Audio
	- Unknown
    
- Analytics
	- Unknown
    
- Networking
	- Unknown
    

## **9. Monetization (If Applicable)**

- Premium (one-time purchase)
- Microtransactions
- DLC

