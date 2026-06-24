Config = {}

Config.Debug = false

Config.Locale = 'en'

-- World table locations. Each entry spawns one chess set.
-- coords is the table prop spawn point (world space). The shipped value is just
Config.Tables = {
    {
        coords  = vector3(-1823.58, -1251.83, 13.02),  
        heading = 0.0,
        blip = {
            enable = true,
            sprite = 459,   
            color  = 0,
            scale  = 0.8,
            label  = 'Chess Table',
        },
    },
}

-- Prop model names from the bzzz_chess DLC.
Config.Models = {
    table  = 'bzzz_chess_table_a',
    board  = 'bzzz_chess_board_a',
    chair  = 'bzzz_chess_chair_a',
}

-- Piece models indexed by color ('w'/'b') then piece type (1=pawn,2=rook,3=knight,4=bishop,5=queen,6=king).
Config.PieceModels = {
    w = {
        [1] = 'bzzz_chess_color_a1',  -- pawn
        [2] = 'bzzz_chess_color_a2',  -- rook
        [3] = 'bzzz_chess_color_a3',  -- knight
        [4] = 'bzzz_chess_color_a4',  -- bishop
        [5] = 'bzzz_chess_color_a5',  -- queen
        [6] = 'bzzz_chess_color_a6',  -- king
    },
    b = {
        [1] = 'bzzz_chess_color_b1',
        [2] = 'bzzz_chess_color_b2',
        [3] = 'bzzz_chess_color_b3',
        [4] = 'bzzz_chess_color_b4',
        [5] = 'bzzz_chess_color_b5',
        [6] = 'bzzz_chess_color_b6',
    },
}

-- Board geometry - all offsets in meters, from the bzzz data files.
-- Square(file, rank) world offset from the board entity = origin + ((file-1)*step, (rank-1)*step, 0).
-- Tweak only if your board prop was rescaled; otherwise leave as-is.
Config.Board = {
    attach = vec3(0.0, 0.0, 0.400),      -- board entity offset relative to the table entity
    origin = vec3(-0.21, -0.21, 0.002),  -- a1 square offset relative to the board entity
    step   = 0.06,                        -- center-to-center distance between adjacent squares
}

-- Chair placement relative to the table entity. Each player sits on the side of
-- their own pieces (white = rank 1 / -Y end, black = rank 8 / +Y end) so the
-- board camera shows them their own back rank along the bottom of the screen.
-- heading is the world heading the seated ped faces (toward the board / opponent).
Config.Seats = {
    { offset = vec3(0.0, -0.595, -0.180), heading = 0.0 },    -- white side (rank 1)
    { offset = vec3(0.0,  0.595, -0.180), heading = 180.0 },  -- black side (rank 8)
}

-- Ped position relative to its chair entity when sitting.
-- Negative Z lowers the ped onto the seat; tune this if peds sit too high or sink
-- below the chair (it depends on where the chair prop's origin sits).
Config.PedSitOffset = vec3(0.0, 0.0, 0.50)

-- Animation dict and clip names from the bzzz DLC.
-- idle plays while waiting for the opponent; move plays when making a move.
Config.Anims = {
    dict = 'bzzz_chess_animations',
    idle = 'bzzz_chess_sit_a',
    move = 'bzzz_chess_sit_b',
}

-- Overhead spectator/lobby camera parameters.
-- overheadHeight: meters above the board surface.
-- tilt: negative = looking down (e.g. -75 gives a near-top-down view).
-- back: meters the camera sits behind your own side, so the whole board fits.
-- orbitSpeed: degrees per second during the lobby idle orbit.
Config.Camera = {
    overheadHeight = 1.35,
    tilt           = -68.0,
    fov            = 42.0,
    back           = 0.34,
    orbitSpeed     = 8.0,
}

-- Betting system.
-- account: 'cash' or 'bank'. rakePercent: 0 means full pot goes to winner (no house cut).
-- presets are the quick-select bet amounts shown in the UI.
Config.Betting = {
    enabled      = true,
    account      = 'cash',
    min          = 100,
    max          = 50000,
    presets      = { 100, 500, 1000, 5000 },
    rakePercent  = 0,
}

-- AI difficulty levels.
-- depth: minimax search depth (higher = stronger, slower).
-- blunder: probability [0..1] of picking a random legal move instead of the best one (simulates mistakes).
-- thinkMs: artificial delay before the AI responds (makes it feel less instant).
Config.AI = {
    easy   = { depth = 2, blunder = 0.30, thinkMs = 600  },
    medium = { depth = 3, blunder = 0.08, thinkMs = 900  },
    hard   = { depth = 4, blunder = 0.0,  thinkMs = 1400 },
}

-- Warm night-time spotlight over the table.
-- Active only between startHour and endHour (24-hour clock; endHour < startHour means it wraps past midnight).
Config.Spotlight = {
    enable    = true,
    startHour = 20,
    endHour   = 6,
    color     = { 255, 180, 90 },  -- warm orange-white
    brightness = 6.0,
    range      = 4.0,
}

-- Sound trigger names (matched to the NUI audio events in web/src/hooks/useSound.js).
-- volume applies globally to all chess sounds.
Config.Sounds = {
    volume  = 0.5,
    open    = 'open',
    select  = 'select',
    grab    = 'grab',
    move    = 'move',
    capture = 'capture',
    check   = 'check',
    win     = 'win',
    lose    = 'lose',
}

-- Streaming radius for table props. Beyond this the props aren't rendered or interactable.
-- Keep below 50 to avoid flooding the client with entities at busy intersections.
Config.RenderDistance = 25.0

-- Captured-piece tray.
-- Captured pieces sit in two short rows beside the board, one side per color.
-- All offsets are relative to the board entity (same reference frame as Config.Board.origin).
-- "white" = tray for captured white pieces (taken by black), placed on white's far side.
-- "black" = tray for captured black pieces (taken by white), placed on black's far side.
Config.Tray = {
    step   = 0.05,    -- Y spacing between consecutive captured pieces in a row
    perRow = 8,       -- number of pieces per row before wrapping onto the next row
    rowGap = 0.05,    -- X gap per extra row (rows grow inward, toward the board)
    white  = { base = vec3(-0.31, -0.21, 0.002) },  -- captured WHITE pieces (taken by black)
    black  = { base = vec3( 0.31,  0.21, 0.002) },  -- captured BLACK pieces (taken by white)
}
