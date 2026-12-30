# Runtime systems

```mermaid
flowchart TD
  Settings -->|"preset, input"| Game
  SaveGame -->|"campaign state"| Game
  Game -->|"loads and swaps"| Level
  Game --> Screens["Menus, HUD, touch"]
  Level --> Director["MissionDirector"]
  Campaign["campaign.gd<br/>missions as data"] --> Director
  Level --> Player
  Level --> Machines
  Level --> Lamps
  Lamps -->|"light level"| Player
  Player -->|"visibility, noise"| Machines
  Machines -->|"bolts"| Player
  Player -->|"pulse"| Machines
  Director -->|"checkpoint"| SaveGame
  Events["Events<br/>signal bus"] --- Director
  Events --- Screens
  Events --- Audio
```
