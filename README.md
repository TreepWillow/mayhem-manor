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

# Mayhem Manor - Game Design Document

---

# 1. High-Level Overview

## Game Title

**Mayhem Manor**

## Game Concept / Elevator Pitch

Mayhem Manor is a 2-8 player competitive party game where ghosts fight for control over a human body trapped inside a haunted manor.

Players take turns controlling the body while competing ghosts possess haunted objects throughout the manor to attack, sabotage, and steal control. The goal of each ghost is to collect their lost memory fragments and escape the manor while surviving the attacks of the other ghosts.

## Genre

- Multiplayer Party Game
- King of the Hill
- Fast-Paced Competitive
- Haunted Mansion
- Trap / Death Run

## Target Platforms

- PC
- Console

## Target Audience

Casually competitive players looking for:
- Fast matches
- Chaos with friends
- Easy-to-learn mechanics
- High replayability

## Unique Selling Points

- Multiple players fighting over control of one shared body
- Ghosts use the environment as weapons
- Players compete while temporarily cooperating to stop the current body
- Haunted mansion theme with interactive objects
- Information-based gameplay between the hunted body and hidden ghosts

---

# 2. Core Gameplay Loop

## Main Gameplay Loop

1. Ghosts explore the manor
2. Ghosts possess objects
3. Ghosts wait and prepare attacks
4. Ghosts trigger object abilities
5. Body loses Sanity
6. Ghost with the highest Sanity damage becomes the next body
7. New body collects memory fragments
8. Ghosts track and sabotage the body
9. Body reaches the front door
10. Body escapes and wins

---

# 3. Game Objective

## Ghost Goal

Each player is a ghost attempting to:

1. Gain control of the body
2. Collect all personal memory fragments
3. Reach the front door
4. Escape the manor

## Body Goal

The current body must:

- Survive attacks from ghosts
- Manage Sanity
- Collect their memory fragments
- Reach the front door

---

# 4. Player States

Players exist in three primary states.

---

# Body State

The player currently controls the human body.

## Abilities

The Body can:

- Move around the manor
- Collect memory fragments
- Use Body Role abilities
- Dodge object attacks
- Break environmental obstacles

## Limitations

The Body:

- Cannot see ghosts
- Cannot leave before collecting all fragments
- Has limited vision
- Is constantly losing Sanity

---

# Ghost State

The player is not controlling the body.

## Abilities

Ghosts can:

- Move through walls
- See the body anywhere on the map
- See other ghosts
- See the body's memory fragment locations
- Possess objects
- Use Ghost Role abilities

## Limitations

Ghosts:

- Cannot collide with the body
- Cannot damage other ghosts
- Must physically travel to objects before possessing them

---

# Possessing Object State

A ghost is currently controlling a haunted object.

## Entering Possession

To possess an object:

1. Ghost moves next to object
2. Player activates Possess ability
3. Ghost enters the object

## While Possessing

The ghost:

- Cannot move around the map
- Can trigger the object's ability
- Can remain inside the object indefinitely
- Can leave the object manually

## Leaving Possession

A ghost can leave an object by activating Possess again.

Exceptions:
- Cannot leave during an active attack

---

# 5. Body Possession System

## Becoming The Next Body

When the current body loses control:

The next body is determined by:

1. Player who dealt the most Sanity damage
2. If tied:
   - Closest ghost to the body wins

This allows players to regain control multiple times during a match.

Example:

Player A controls body.

Player B steals the body.

Player A deals the most damage to Player B.

Player A can become the body again.

---

# 6. Sanity System

Sanity is the main resource controlling body possession.

## Body Sanity

The body has a visible Sanity bar.

Sanity decreases from:

- Passive drain over time
- Object attacks
- Ghost abilities

When Sanity reaches zero:

- Current player is ejected from the body
- Next ghost gains control

---

## Ghost Sanity Usage

Ghosts may spend Sanity while not controlling the body.

Benefits:

- Stronger abilities
- More powerful attacks

Cost:

- Reduced starting Sanity when they next gain the body

This creates a risk/reward decision:

"Do I spend Sanity now to steal control, or save it for when I become the body?"

---

# 7. Body Ejection

When removed from the body:

- Ghost is launched a short distance away
- Direction is away from the body
- Ghost briefly loses positioning advantage

---

# 8. Memory Fragment System

## General Rules

Each player has their own set of memory fragments.

Players do not compete for the same fragments.

When collected:

- The fragment disappears for that player only

## Classic Mode

Fragments:

- Are placed around the manor
- Have visible indicators on the map
- Guide players toward their objectives

## Future Modes

Possible alternate systems:

- Hidden fragments revealed nearby
- Random exploration
- Limited information modes

---

# 9. Manor Design

## Map Structure

The manor contains:

- Rooms
- Hallways
- Objects
- Obstacles
- Memory fragment locations

The manor is designed as one connected floor.

Possible future expansion:

- Teleporting hallways
- Additional floors

---

# 10. Object System

Objects are the main weapons of ghosts.

## Object Rules

- Only ghosts can possess objects
- Only one ghost can possess an object at a time
- Objects only damage the body
- Each object has unique abilities

---

## Object Properties

Each object has:

- Unique attack
- Unique Sanity damage
- Unique cooldown
- Unique warning effects

---

## Object Examples

### Chandelier

- Large area attack
- High damage
- Long cooldown

### Piano

- Sound-based attack
- Reveals location
- Medium cooldown

### Fireplace

- Area denial
- Forces movement

### Bookshelf

- Falling object attack
- High burst damage

---

# 11. Possessed Object Detection

The Body cannot directly see ghosts.

Possessed objects provide subtle warnings.

## Object States

### Normal

No indication.

### Haunted

Small clues:

- Slight movement
- Sounds
- Environmental effects

### Attacking

Strong warning:

- Object shaking
- Audio cue
- Visual effects

The goal is to create prediction rather than unavoidable damage.

---

# 12. Combat / Interaction

## Body Dodge Ability

The Body has a Dodge ability.

Effects:

- 0.5 seconds of invulnerability
- Can block object attacks

Successful block:

- Shorter cooldown

Failed dodge:

- Medium cooldown

Directional input:

- Converts dodge into a roll

---

# 13. Roles

Players select roles that modify gameplay.

---

# Body Roles

Body Roles provide:

- Passive bonuses
- Active abilities

Examples:

## Athlete

Passive:
- Faster movement

Ability:
- Improved dodge

---

## Survivor

Passive:
- Reduced Sanity drain

Ability:
- Temporary damage resistance

---

## Scout

Passive:
- Improved vision

Ability:
- Detect nearby threats

---

# Ghost Roles

Ghost Roles provide:

- Unique ghost abilities
- Different playstyles

Examples:

## Trickster

- Creates distractions
- Confuses the body

## Poltergeist

- Strong object attacks

## Phantom

- Stealth-focused abilities

---

# 14. Vision System

## Ghost Vision

Ghosts can:

- See the body anywhere on the map
- See memory fragment locations
- See other ghosts

Role abilities may modify this.

---

## Body Vision

The body has limited vision.

The body can see:

- Nearby environment
- Memory fragments
- Important objectives

The body cannot see:

- Ghosts
- Distant objects
- Hidden threats

---

# 15. Escape System

## Front Door Escape

The body cannot leave until:

- All personal memory fragments are collected

To escape:

1. Reach the front door
2. Begin escape action/channel
3. Survive ghost attacks
4. Escape successfully

---

## Game Modes

## Classic Mode

- First player to escape wins

## Manor Mayhem

- Multiple players can escape
- Match continues after first escape

## Future Modes

Possible:
- Time limit modes
- Hidden fragment modes
- Team modes

---

# 16. UI / HUD

## Body HUD

Displays:

- Sanity bar
- Current role
- Abilities
- Cooldowns
- Fragment objectives

---

## Ghost HUD

Displays:

- Body location
- Fragment locations
- Possessed object status
- Ability cooldowns

---

# 17. Controls

## Keyboard and Mouse

Movement:
- WASD / Arrow Keys

Abilities:
- Space: Dodge / Possess
- Left Click: Primary Ability
- Right Click: Secondary Ability

---

## Controller

Movement:
- Left Stick

Abilities:
- A: Dodge / Possess
- X: Primary Ability
- Y: Secondary Ability

---

# 18. Audio Design

## Music

Style:

- Fast-paced spooky manor music
- Chaotic but playful

---

## Sound Effects

Include:

- Object possession
- Object attacks
- Body transfer
- Sanity damage
- Walking
- Abilities
- Menu interactions

---

# 19. Technical Design

## Engine

Godot

## Platforms

- PC
- Console

## Networking

To Be Determined

Possible:
- Godot Multiplayer
- Steam Networking

## Physics

To Be Determined

## Audio Middleware

To Be Determined

## Analytics

To Be Determined

---

# 20. Monetization

Currently:

Not planned

Possible future additions:

- Cosmetic customization
- Ghost skins
- Body customization
- Manor themes

---

# 21. Development Priorities

## Prototype

Required:

- Basic movement
- Body state
- Ghost state
- Object possession
- Sanity system
- One room
- Several objects

---

## Alpha

Add:

- Multiplayer
- Roles
- Multiple rooms
- Memory fragments
- Escape system

---

## Beta

Add:

- Full manor
- Audio
- Visual polish
- Balance testing

---

## Release

Add:

- More maps
- More roles
- More objects
- Cosmetics