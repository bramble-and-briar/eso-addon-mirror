-- Value names come from ESO's current list, including hardware-dependent choices.
local descriptions = {}

local function Describe(setting, description, performance, values)
    descriptions[setting] = {
        description = description,
        performance = performance,
        values = values,
    }
end

local vfxValues = {
    VFX_INTENSITY_VALUE_NORMAL = "Full visibility for this group of effects.",
    VFX_INTENSITY_VALUE_LOW = "Reduces the visibility of these effects.",
    VFX_INTENSITY_VALUE_MINIMAL = "Applies the strongest reduction for this group.",
}

-- Display
Describe("GRAPHICS_SETTING_FULLSCREEN",
    "Controls how ESO occupies your desktop. This affects window borders, switching to other apps, and which display and resolution options are available.",
    "Usually low | GPU and display presentation. At the same resolution, differences depend on the OS and driver. Changing how many pixels ESO renders usually matters more.",
    {
        FULLSCREEN_MODE_WINDOWED = "Runs in a regular desktop window that you can move and resize.",
        FULLSCREEN_MODE_FULLSCREEN_WINDOWED = "Fills the display in a borderless window for easy app switching.",
        FULLSCREEN_MODE_FULLSCREEN_EXCLUSIVE = "Uses exclusive full-screen presentation on the selected display.",
    })

Describe("GRAPHICS_SETTING_ACTIVE_DISPLAY",
    "Selects the connected monitor ESO uses in a full-screen display mode. The monitor determines the resolutions, refresh rates, and HDR capabilities available to ESO.",
    "Indirect | GPU and display. Choosing a different monitor has little cost by itself. Higher resolution increases GPU work, and a higher refresh rate can allow ESO to draw more frames.",
    "Each choice is a detected display. Pick the monitor you want ESO to fill. In regular Windowed mode, move the game window to the desired monitor.")

Describe("GRAPHICS_SETTING_RESOLUTION",
    "Sets the dimensions of the game image. More pixels make fine detail and edges clearer. SubSampling, DLSS, or FSR can change the internal 3D render resolution independently.",
    "High when GPU-limited | GPU and VRAM. At native render scale, 4K has four times the pixels of 1080p. Higher resolutions increase shading work and framebuffer memory. Gains from lowering it may be small if the CPU limits FPS.",
    "The display determines which width x height pairs are available. Native resolution is usually sharpest. Lower values trade detail for faster rendering. Match your display's aspect ratio for correct proportions.")

Describe("GRAPHICS_SETTING_VSYNC",
    "Synchronizes frame presentation with your display's refresh cycles so the monitor is less likely to show pieces of two different frames at once, an artifact called tearing.",
    "Variable | Display pacing, with indirect CPU and GPU effects. VSync can cap presented FPS and add input latency. If ESO misses refresh deadlines, frame pacing can feel uneven.",
    "Off: Frames can be presented without waiting for the next refresh, which may tear.\nOn: Syncs presentation to the display for a cleaner image.")

Describe("GRAPHICS_SETTING_RENDERTHREAD",
    "Lets ESO prepare rendering work on a separate CPU thread. That allows some render work to run in parallel with other tasks on the main game thread.",
    "Potentially high | CPU. Can improve FPS and frame pacing if ESO's main thread is the bottleneck. Expect smaller gains when the GPU is already the limiting factor.",
    "Off: Uses ESO's default rendering path without the separate render thread.\nOn: Enables the separate render thread. Restart ESO to apply the change.")

Describe("GRAPHICS_SETTING_ENERGY_SUSTAINABILITY_SCREEN_DIM_AND_RESOLUTION",
    "Reduces graphics work after you leave ESO idle. On PC the game dims the display and lowers the rendering resolution. Normal rendering resumes when you return.",
    "Potentially high while idle | GPU. Fewer pixels reduce GPU load and power use. During active play this setting has no direct FPS cost.",
    {
        ENERGY_SUSTAINABILITY_SCREEN_DIM_AND_RESOLUTION_FIVE_MINS = "Starts reducing power after five minutes of inactivity.",
        ENERGY_SUSTAINABILITY_SCREEN_DIM_AND_RESOLUTION_TEN_MINS = "Waits ten minutes before reducing power.",
        ENERGY_SUSTAINABILITY_SCREEN_DIM_AND_RESOLUTION_DISABLED = "Keeps the usual rendering resolution while idle.",
    })

Describe("GRAPHICS_SETTING_USE_BACKGROUND_FPS_LIMIT",
    "Limits how often ESO draws frames when the game window loses focus, such as when you switch to a browser or another game.",
    "Potentially high while unfocused | CPU and GPU. Drawing fewer background frames frees resources for the active app and reduces power use. Foreground FPS is unaffected.",
    "Off: ESO uses its usual frame pacing in the background.\nOn: Uses the FPS Limit value while the game is in the background.")

Describe("GRAPHICS_SETTING_BACKGROUND_FPS_LIMIT",
    "Sets the maximum frame rate of an unfocused ESO window when Limit Background FPS is enabled. This can help when ESO is open on another monitor.",
    "Variable while unfocused | CPU and GPU. Lower caps save more work and power. Higher caps keep background motion smoother when the hardware can reach them.",
    "10 FPS is the lowest cap and saves the most work. 100 FPS is the highest cap. Intermediate values trade background smoothness for lower usage.")

Describe("GRAPHICS_SETTING_GAMMA_ADJUSTMENT",
    "Adjusts the brightness curve of the SDR image, especially the visibility of midtones and darker details. It changes the displayed image tone.",
    "Negligible | Display calibration. Moving the slider has no meaningful CPU, GPU, or memory impact.",
    "Lower values darken the image. Higher values lift midtones and make dark detail easier to see. Excessively high values can make blacks appear washed out.")

Describe("OPTIONS_CUSTOM_SETTING_GAMMA_ADJUST",
    "Opens a calibration screen with a reference image so you can adjust the SDR brightness curve for your display and ambient lighting.",
    "Negligible | Display calibration. Gamma does not add meaningful CPU, GPU, or memory load.",
    "Open the calibration screen and follow its reference image. Move the slider until the requested detail is just visible, then confirm.")

Describe("GRAPHICS_SETTING_HDR_ENABLED",
    "Switches the game to High Dynamic Range output on a compatible display. HDR can show brighter highlights and more gradation between dark and bright areas. The display and operating system must support HDR.",
    "Usually low | GPU and display. The HDR output path can use different buffer formats. Scene complexity, render resolution, and graphics quality usually have much larger effects on FPS.",
    "Off: Standard Dynamic Range with SDR gamma controls.\nOn: HDR output when supported, with HDR-specific calibration controls.")

Describe("GRAPHICS_SETTING_HDR_PEAK_BRIGHTNESS",
    "Sets the intended upper brightness for HDR highlights such as bright skies, glints, and magical flashes. ESO uses this target to map its brightest scene values to the display.",
    "Negligible | Display calibration. The slider changes tone mapping; it has no meaningful CPU, GPU, or memory cost.",
    "200 to 1,000 nits. Use a value near your display's usable HDR peak. Too low can flatten highlights. Too high can make them clip or look less distinct, depending on the display.")

Describe("GRAPHICS_SETTING_HDR_SCENE_BRIGHTNESS",
    "Adjusts the overall brightness of the rendered world in HDR, including terrain, characters, and lighting. UI brightness has its own control.",
    "Negligible | Display calibration. This changes scene tone mapping with no meaningful frame-rate or memory effect.",
    "0.8 to 2.0. Lower values darken the world. Higher values brighten it. Around 1.0 gives a practical starting point for calibration.")

Describe("GRAPHICS_SETTING_HDR_SCENE_CONTRAST",
    "Changes the separation between dark and bright tones in the HDR world. It affects how much shading detail you can distinguish in dark interiors and bright outdoor areas.",
    "Negligible | Display calibration. Changes how tones are mapped, with no meaningful CPU, GPU, or memory impact.",
    "0.8 to 2.4. Lower values soften the difference between dark and bright areas. Higher values make it stronger and can hide detail at the extremes.")

Describe("GRAPHICS_SETTING_HDR_UI_BRIGHTNESS",
    "Adjusts the brightness of HDR interface elements such as text, menus, and HUD markers independently of the scene.",
    "Negligible | Display calibration. Changes UI output brightness with no meaningful FPS or memory effect.",
    "0.8 to 1.5. Lower values make the UI less glaring. Higher values make it stand out more against the world.")

Describe("GRAPHICS_SETTING_HDR_UI_CONTRAST",
    "Changes the tonal separation within the HDR interface, affecting how strongly text, icons, and menu backgrounds stand apart.",
    "Negligible | Display calibration. Has no meaningful CPU, GPU, or memory impact.",
    "0.8 to 1.4. Lower values soften UI tones. Higher values increase their separation.")

Describe("GRAPHICS_SETTING_HDR_MODE",
    "Chooses the colour and tone treatment ESO applies to its HDR image. Both modes use the HDR output path and work with the HDR calibration sliders.",
    "Negligible | Display calibration. Changing the HDR look has no meaningful FPS or memory effect.",
    {
        HDR_MODE_DEFAULT = "Uses the standard HDR colour treatment.",
        HDR_MODE_VIBRANT = "Gives HDR colours a more vivid presentation.",
    })

-- Interface
Describe("UI_SETTING_USE_CUSTOM_SCALE",
    "Lets you override the normal size of keyboard-mode text, menus, and HUD elements. Use it to fit more interface on screen or make controls easier to read.",
    "Negligible | Interface rendering. This has no meaningful effect on world rendering, FPS, or memory use.",
    "Off: Uses ESO's standard keyboard interface scale.\nOn: Uses the Custom Scale slider for the keyboard interface.")

Describe("UI_SETTING_CUSTOM_SCALE",
    "Scales the keyboard interface, including HUD elements and menu text. The 3D scene keeps its own resolution and level of detail.",
    "Negligible | Interface rendering. Large UI elements can cover more screen pixels, but scene rendering usually dominates frame time.",
    "Lower makes interface elements smaller and leaves more space for the world. Higher makes text and controls larger. Adjust while checking your HUD and inventory for legibility.")

Describe("UI_SETTING_USE_GAMEPAD_CUSTOM_SCALE",
    "Lets you override the default size of text, menus, and HUD elements when using ESO's gamepad interface.",
    "Negligible | Interface rendering. The underlying 3D rendering workload is essentially unchanged.",
    "Off: Uses ESO's standard gamepad interface scale.\nOn: Uses the Custom Scale slider for the gamepad interface.")

Describe("UI_SETTING_GAMEPAD_CUSTOM_SCALE",
    "Scales the gamepad interface so you can balance readable text and menu spacing against how much of the world stays visible.",
    "Negligible | Interface rendering. Has no meaningful impact on world FPS or memory use.",
    "64% is the smallest gamepad interface size and 100% is the largest. Intermediate values change text and control sizes together.")

-- Graphics
Describe("GRAPHICS_SETTING_PRESETS",
    "Applies a bundle of graphics settings at once. Use a preset as a starting point, then adjust individual options for the effects that matter to you.",
    "Potentially high | GPU, CPU, and VRAM. Higher presets can raise resolution, shadow, geometry, or texture workloads together. The largest gain from lowering the preset depends on the current bottleneck.",
    {
        GRAPHICS_PRESETS_MINIMUM = "Uses the lightest overall starting profile.",
        GRAPHICS_PRESETS_LOW = "Keeps the graphics workload low with simpler effects.",
        GRAPHICS_PRESETS_MEDIUM = "Balances detail and rendering cost.",
        GRAPHICS_PRESETS_HIGH = "Increases scene detail and the quality of multiple effects.",
        GRAPHICS_PRESETS_ULTRA = "Targets high visual fidelity across the advanced options.",
        GRAPHICS_PRESETS_MAXIMUM = "Applies ESO's highest bundled quality profile.",
        GRAPHICS_PRESETS_CUSTOM = "Shows that advanced settings are individually configured.",
    })

Describe("GRAPHICS_SETTING_MIP_LOAD_SKIP_LEVELS",
    "Sets how much fine detail is available in the textures wrapped around characters, gear, buildings, and terrain. Close-up and large surfaces show the clearest difference between tiers.",
    "High VRAM impact | VRAM first, with possible spillover to system RAM. FPS may change little when textures fit in VRAM. Going over the memory budget can cause texture pop-in, stutter, or slow loading.",
    {
        TEX_RES_CHOICE_LOW = "Uses smaller, softer textures and saves the most video memory.",
        TEX_RES_CHOICE_MEDIUM = "Keeps more texture detail with a moderate memory budget.",
        TEX_RES_CHOICE_HIGH = "Keeps the sharpest textures and needs the most video memory.",
    })

Describe("GRAPHICS_SETTING_ANTIALIASING_TYPE",
    "Reduces stair-step edges and shimmering on thin details such as foliage and railings. Methods range from a quick smoothing pass to temporal reconstruction using information from earlier frames.",
    "Low to high | GPU. FXAA is light, while temporal methods require more processing. DLSS can improve GPU-limited FPS by rendering fewer pixels first. CPU-limited scenes may gain little.",
    {
        ANTIALIASING_TYPE_NONE = "Leaves edges untreated. Fine detail may shimmer while moving.",
        ANTIALIASING_TYPE_FXAA = "Smooths visible edges in a quick pass. It can soften fine detail.",
        ANTIALIASING_TYPE_TAA = "Uses past frames to calm shimmer. Can look softer in motion.",
        ANTIALIASING_TYPE_DLSS = "Uses supported NVIDIA RTX hardware to reconstruct a higher-resolution image. DLSS Mode sets the quality trade-off.",
        ANTIALIASING_TYPE_NVAA = "Uses NVIDIA's temporal anti-aliasing at native resolution. Prioritizes image quality over FPS gains.",
    })

Describe("GRAPHICS_SETTING_DLSS_MODE",
    "Sets the internal render resolution NVIDIA DLSS uses to reconstruct the final image. The output resolution remains the same across these modes.",
    "Medium to high | GPU. More aggressive modes save more pixel work, especially at high output resolutions. Benefits shrink when CPU work limits the frame rate.",
    {
        DLSS_MODE_QUALITY = "Highest internal resolution of the three modes and the best fine detail.",
        DLSS_MODE_BALANCED = "Middle ground between sharpness and GPU savings.",
        DLSS_MODE_PERFORMANCE = "Lowest internal resolution of the three modes and the largest potential GPU savings.",
    })

Describe("GRAPHICS_SETTING_FSR_MODE",
    "Controls AMD FidelityFX Super Resolution, a spatial upscaler that enlarges and sharpens a lower-resolution 3D image. ESO offers it when the selected anti-aliasing mode is compatible.",
    "Medium to high | GPU. More aggressive modes reduce pixel work but can soften fine detail or make shimmering more visible. CPU-limited FPS may barely change.",
    {
        FSR_MODE_OFF = "Uses no FSR upscaling.",
        FSR_MODE_ULTRA_QUALITY = "Uses the highest FSR internal resolution for the clearest image.",
        FSR_MODE_QUALITY = "Trades some sharpness for a larger GPU saving.",
        FSR_MODE_BALANCED = "Uses a lower internal resolution for additional savings.",
        FSR_MODE_PERFORMANCE = "Uses the lowest FSR internal resolution, with the largest loss of fine detail.",
    })

Describe("GRAPHICS_SETTING_SUB_SAMPLING",
    "Controls the resolution used for the 3D world before it is scaled to the display. Menus and HUD text retain their normal resolution. ESO disables this setting when an upscaler takes control.",
    "High when GPU-limited | GPU and some VRAM. Lowering the internal resolution reduces pixel shading, post-processing work, and the size of some render buffers.",
    {
        SUB_SAMPLING_MODE_LOW = "Uses the lowest internal render resolution and gives the softest world image.",
        SUB_SAMPLING_MODE_MEDIUM = "Improves world sharpness with moderate GPU cost.",
        SUB_SAMPLING_MODE_NORMAL = "Uses the highest render scale in this control for the sharpest world image.",
    })

Describe("GRAPHICS_SETTING_SHADOWS",
    "Controls shadows cast by characters, objects, and scenery. Higher tiers generally show sharper shadows, draw them farther away, and allow more objects to cast them.",
    "Medium to high | GPU first, with CPU work for additional shadow casters and some VRAM for shadow maps. Dense scenes with many moving characters can show larger changes.",
    {
        SHADOWS_CHOICE_OFF = "Disables this set of dynamic shadows.",
        SHADOWS_CHOICE_LOW = "Uses shorter-range, simpler shadows.",
        SHADOWS_CHOICE_MEDIUM = "Adds detail and coverage at a moderate cost.",
        SHADOWS_CHOICE_HIGH = "Improves distance and sharpness, with more potential casters.",
        SHADOWS_CHOICE_ULTRA = "Uses the highest shadow quality and the largest rendering budget.",
    })

Describe("GRAPHICS_SETTING_SCREENSPACE_WATER_REFLECTION_QUALITY",
    "Builds reflections on water from objects and lighting already rendered in the camera image. Reflections can fade near screen edges or miss objects outside the view.",
    "Low to high | GPU. Higher levels spend more time tracing and filtering reflections. The cost is scene-dependent and usually stands out most when water fills much of the screen.",
    {
        SCREENSPACE_WATER_REFLECTION_QUALITY_OFF = "Disables the screen-space water reflection pass.",
        SCREENSPACE_WATER_REFLECTION_QUALITY_LOW = "Uses the least detailed screen-space reflection pass.",
        SCREENSPACE_WATER_REFLECTION_QUALITY_MEDIUM = "Improves the definition and stability of reflections.",
        SCREENSPACE_WATER_REFLECTION_QUALITY_HIGH = "Uses a higher quality reflection pass at greater GPU cost.",
        SCREENSPACE_WATER_REFLECTION_QUALITY_ULTRA = "Uses the most detailed and expensive screen-space option.",
    })

Describe("GRAPHICS_SETTING_PLANAR_WATER_REFLECTION_QUALITY",
    "Renders a reflected view of the scene for compatible water surfaces. This can show scenery outside the camera view. Unsupported water surfaces fall back to screen-space reflections when those are enabled.",
    "Potentially high near water | GPU, with some additional CPU work and VRAM. A second view requires more draw work and render targets. Areas without eligible water see little difference.",
    {
        PLANAR_WATER_REFLECTION_QUALITY_OFF = "Skips the planar pass. Use screen-space reflections for a cheaper option.",
        PLANAR_WATER_REFLECTION_QUALITY_MEDIUM = "Renders planar reflections at a lower detail and resolution.",
        PLANAR_WATER_REFLECTION_QUALITY_HIGH = "Renders sharper, more detailed reflections at the highest cost.",
    })

Describe("GRAPHICS_SETTING_PFX_GLOBAL_MAXIMUM",
    "Sets the pool limit for active particle systems such as sparks, smoke, and spell visuals. A particle system can emit many individual particles.",
    "Low in quiet scenes, medium to high in busy fights | CPU and GPU. More active systems can add simulation and rendering work. The cap mainly matters when enough effects are present to reach it.",
    "768 allows the fewest simultaneous systems. 2,048 allows the most. Intermediate values balance effect density and workload. ESO applies this setting after you log out or change locations.")

Describe("GRAPHICS_SETTING_PFX_SUPPRESS_DISTANCE",
    "Controls how far away noncritical particle effects remain visible. The cutoff affects distant visual detail from effects such as environmental sparks, smoke, and spell particles.",
    "Low to medium | CPU and GPU. A shorter distance reduces the number of distant effects to update or draw, especially in busy scenes with a clear line of sight.",
    "35 is the shortest visibility range for these effects. 100 is the longest. Intermediate values balance distant effect visibility and workload.")

Describe("GRAPHICS_SETTING_VIEW_DISTANCE",
    "Changes how far ESO draws selected scenery and world objects. Higher values keep distant areas fuller. Lower values can make props and detail appear closer to the camera.",
    "Medium to high | CPU and GPU, with secondary RAM and VRAM pressure. More visible objects increase submission and drawing work and may require more assets to stay loaded.",
    "0 is the shortest displayed slider value and 100 is the longest. Intermediate values trade distant detail and reduced pop-in for extra draw work.")

Describe("GRAPHICS_SETTING_AMBIENT_OCCLUSION_TYPE",
    "Adds contact shading to creases, corners, and places where surfaces meet. Screen Space GI also approximates indirect light bounces from nearby surfaces visible to the camera.",
    "Low to high | GPU. SSAO is the lightest enabled mode. More detailed methods sample more scene data, and Screen Space GI adds indirect lighting work.",
    {
        AMBIENT_OCCLUSION_TYPE_NONE = "Disables the added contact-shading pass.",
        AMBIENT_OCCLUSION_TYPE_SSAO = "Uses a basic screen-space contact shadow approximation.",
        AMBIENT_OCCLUSION_TYPE_HBAO = "Uses depth and nearby silhouettes for more convincing contact shading.",
        AMBIENT_OCCLUSION_TYPE_LSAO = "Uses a more detailed, more expensive occlusion method than HBAO.",
        AMBIENT_OCCLUSION_TYPE_SSGI = "Adds screen-space indirect light bounces for the richest lighting and highest cost.",
    })

Describe("GRAPHICS_SETTING_OCCLUSION_CULLING_ENABLED",
    "Uses CPU visibility checks to skip drawing objects hidden behind solid scenery, such as a room on the far side of a wall. The checks save GPU work when there are many obscured objects.",
    "Variable | Trades CPU time for GPU savings. It can help GPU-limited scenes with many hidden objects. Its extra CPU work can provide little benefit in open or CPU-limited scenes.",
    "Off: Skips this extra CPU-based visibility check.\nOn: Enables the check so fewer hidden objects need GPU rendering.")

Describe("GRAPHICS_SETTING_CLUTTER_2D_QUALITY",
    "Controls decorative grass and small ground clutter. Higher settings make vegetation denser and visible farther from the camera.",
    "Low to medium, potentially higher in lush areas | GPU first, with some CPU submission work. Overlapping grass can make the GPU shade the same pixels multiple times.",
    {
        CLUTTER_QUALITY_OFF = "Disables this layer of decorative grass and ground clutter.",
        CLUTTER_QUALITY_LOW = "Shows less clutter around the camera.",
        CLUTTER_QUALITY_MEDIUM = "Balances ground coverage and rendering cost.",
        CLUTTER_QUALITY_HIGH = "Shows denser clutter farther from the camera.",
        CLUTTER_QUALITY_ULTRA = "Uses the highest detail and distance for this layer.",
    })

Describe("GRAPHICS_SETTING_DEPTH_OF_FIELD_MODE",
    "Simulates camera focus by blurring objects outside the focal range. It affects the appearance of distant scenery and scenes where the camera emphasizes a foreground subject.",
    "Low to medium when visible | GPU. More elaborate blur shapes use more filtering work. Cost scales with resolution and how much of the scene is blurred.",
    {
        DEPTH_OF_FIELD_MODE_OFF = "Keeps the scene free of this focus blur.",
        DEPTH_OF_FIELD_MODE_SIMPLE = "Uses a basic blur with the lightest enabled cost.",
        DEPTH_OF_FIELD_MODE_SMOOTH = "Uses softer transitions between sharp and blurred areas.",
        DEPTH_OF_FIELD_MODE_CIRCULAR = "Uses a circular lens-style blur pattern on supported hardware.",
    })

Describe("GRAPHICS_SETTING_CHARACTER_RESOLUTION",
    "Controls how many characters near you use high-resolution detail and how far away that detail is kept. Differences are easiest to see in crowds and group encounters.",
    "Medium to high in crowds | GPU and VRAM, with possible CPU cost for drawing more detailed characters. Quiet scenes with few characters can show little change.",
    {
        CHARACTER_RESOLUTION_LOW = "Limits high-detail rendering to fewer nearby characters.",
        CHARACTER_RESOLUTION_MEDIUM = "Uses a moderate high-detail character budget.",
        CHARACTER_RESOLUTION_HIGH = "Keeps more nearby characters in high detail at farther distances.",
        CHARACTER_RESOLUTION_ULTRA = "Uses the largest high-detail character budget.",
    })

Describe("GRAPHICS_SETTING_BLOOM",
    "Adds a soft halo around bright lights, reflections, and spell effects. It gives intense highlights a glow that spills onto nearby pixels.",
    "Usually low | GPU. The glow uses a post-processing pass. The cost tends to rise at higher render resolutions.",
    "Off: Disables the glow pass for harder edges around bright highlights.\nOn: Adds a soft glow around high-brightness areas.")

Describe("GRAPHICS_SETTING_DISTORTION",
    "Warp effects bend the image behind selected objects, spells, and heat sources, producing effects such as ripples and shimmering air.",
    "Usually low; can increase with overlapping effects | GPU. The distortion pass samples and warps the rendered image where the effect appears.",
    "Off: Disables image warping from these effects.\nOn: Enables warping when affected objects or abilities are visible.")

Describe("GRAPHICS_SETTING_GOD_RAYS",
    "Adds visible rays around the sun when the camera and surrounding scenery line up, such as shafts of light between trees or across a ridge.",
    "Usually low to medium when visible | GPU. The effect adds rendering work in scenes where sunlight rays appear. Interiors or views without visible rays see little change.",
    "Off: Disables sunlight shafts.\nOn: Draws sunlight shafts when scene and camera conditions allow.")

-- Ability effects
Describe("GRAPHICS_SETTING_SHOW_ADDITIONAL_ALLY_EFFECTS",
    "Shows additional persistent offensive ability visuals from allies in dungeons and overland areas. These are the lingering effects you may see on the ground or around an enemy.",
    "Low in small groups, potentially medium or higher in busy fights | CPU and GPU. Showing more effects increases the number to process and the amount of overlapping transparent rendering.",
    "Off: Suppresses the additional persistent ally effects covered by this option.\nOn: Shows those effects for more visual context.")

Describe("GRAPHICS_SETTING_VFX_SELF_INTENSITY",
    "Adjusts how visible the effects from your own abilities are. Use this setting to make your screen easier to read or to keep the full visual feedback of your attacks and abilities.",
    "Usually low | GPU when reducing large or overlapping visuals, with possible CPU savings if an effect is skipped. A less visible effect can still require rendering.",
    vfxValues)

Describe("GRAPHICS_SETTING_VFX_FRIENDLY_INTENSITY",
    "Adjusts how visible effects cast by friendly players are. Lower values can make crowded group fights easier to read through overlapping ally ability visuals.",
    "Low to medium in groups | GPU first, with possible CPU savings when fewer effects are drawn. The benefit depends on how many allies are casting and which visuals ESO reduces.",
    vfxValues)

Describe("GRAPHICS_SETTING_VFX_ENEMY_INTENSITY",
    "Adjusts how visible effects cast by enemy players are. Stronger visibility makes enemy casts easier to spot, while lower visibility helps reduce clutter in large fights.",
    "Low to medium in busy PvP | GPU first, with possible CPU savings when effects are skipped. Gains depend on how many enemy effects overlap and how ESO reduces them.",
    vfxValues)

-- Other native Video rows
Describe("OPTIONS_CUSTOM_SETTING_SCREENSHOT_MODE",
    "Opens the gamepad screenshot interface so you can compose a view with less HUD and menu clutter.",
    "Negligible as a graphics option. The scene still renders with the selected video quality. Hiding interface elements normally saves little frame time.",
    "Select the row to enter Screenshot Mode. Use the on-screen controls to leave it and return to the usual interface.")

Describe("OPTIONS_CUSTOM_SETTING_SCREEN_ADJUST",
    "Opens the safe area adjustment tool. It controls how close interface elements can sit to the edges of the display, which helps on TVs that crop the picture.",
    "Negligible | Interface layout. It changes UI placement, with no meaningful CPU, GPU, or memory cost.",
    "Move the boundaries inward if your display clips the HUD. Move them outward to use more of the screen when all edges are visible.")

Describe("GRAPHICS_SETTING_CONSOLE_ENHANCED_RENDER_QUALITY",
    "Selects a console graphics profile. Profiles bundle display resolution, effects quality, and frame-rate targets appropriate to the console.",
    "High | GPU, with CPU frame time also important in higher-FPS modes. Higher fidelity spends more time on each frame. Performance gives each frame a shorter budget.",
    "Available profiles depend on the console. Fidelity or higher-resolution modes prioritize detail. Performance prioritizes smoother motion.")

Describe("GRAPHICS_SETTING_CAP_CONSOLE_FRAMERATE_IN_MENUS",
    "Lowers how often ESO renders frames while supported menus are open in Performance mode, where high refresh rates are often less useful.",
    "Potentially high in menus | GPU and CPU power use. The cap reduces background rendering and can lower power and heat while menus are open.",
    "Off: Menus use the normal frame-rate behavior.\nOn: Applies the lower menu frame-rate cap when eligible.")

local consoleModeValues = {
    GRAPHICS_MODE_FIDELITY = "Prioritizes image quality, resolution, and visual detail over higher frame rates.",
    GRAPHICS_MODE_PERFORMANCE = "Prioritizes smoother motion by using a higher frame-rate target.",
}

for _, setting in ipairs({ "GRAPHICS_SETTING_GRAPHICS_MODE_PS5", "GRAPHICS_SETTING_GRAPHICS_MODE_XBSS", "GRAPHICS_SETTING_GRAPHICS_MODE_XBSX" }) do
    Describe(setting,
        "Switches between the console's built-in Fidelity and Performance graphics profiles. Each profile has a different frame-time budget and image-quality target.",
        "High | GPU, with CPU frame time also important in Performance mode. Fidelity spends more time rendering each frame, while Performance aims to present frames more frequently.",
        consoleModeValues)
end

GeurtsESOBeast = GeurtsESOBeast or {}
local beast = GeurtsESOBeast
beast.performance = {descriptions = descriptions}
