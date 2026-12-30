# Renderer and preset choice

```mermaid
flowchart TD
  A["Start"] --> B{"Metal, Vulkan or<br/>Direct3D 12 works?"}
  B -->|yes| C["Forward+ or Mobile renderer"]
  B -->|no| D["Compatibility renderer<br/>OpenGL"]
  S["Safe mode"] --> D
  C --> E{"Virtual or<br/>software GPU?"}
  D --> E
  E -->|yes| F["Mobile Low at 40%<br/>absolute mouse"]
  E -->|no| G["Rank the GPU, then lower for<br/>few cores, little memory or old API"]
  G --> H["Recommended preset"]
  F --> I["Player can change everything"]
  H --> I
```
