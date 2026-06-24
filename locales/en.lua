local Strings = {
    en = {
        -- server notifications 
        notify_table_full    = 'Table full - both seats are taken',
        notify_bet_cancelled = "Bet cancelled - a player couldn't cover the stake",

        -- Lobby
        lobby_title          = 'Chess',
        lobby_pvp_label      = 'Play a Friend',
        lobby_pvp_sub        = 'Versus local player',
        lobby_ai_label       = 'Play the Computer',
        lobby_ai_sub         = 'AI opponent',
        lobby_difficulty     = 'Difficulty',
        lobby_easy           = 'Easy',
        lobby_medium         = 'Medium',
        lobby_hard           = 'Hard',
        lobby_bet_toggle     = 'Play for money',
        lobby_bet_currency   = '$',
        lobby_bet_account_cash = 'Cash',
        lobby_bet_account_bank = 'Bank',
        lobby_bet_error      = 'Amount must be between $%s and $%s',
        lobby_play           = 'Play',
        lobby_spectate       = 'Spectate',
        lobby_close          = 'Close',

        -- HUD
        hud_your_move        = 'Your move',
        hud_opp_move         = "Opponent's move",
        hud_white            = 'White',
        hud_black            = 'Black',
        hud_check            = 'Check!',
        hud_checkmate        = 'Checkmate',
        hud_stalemate        = 'Stalemate',
        hud_draw             = 'Draw',

        -- Move log
        movelog_title        = 'Moves',

        -- Pawn promotion
        promote_title        = 'Promote Pawn',
        promote_queen        = 'Queen',
        promote_rook         = 'Rook',
        promote_bishop       = 'Bishop',
        promote_knight       = 'Knight',

        -- Result screen
        result_win_headline  = 'You Win',
        result_lose_headline = 'You Lose',
        result_draw_headline = 'Draw',
        result_abandon_sub   = 'Game abandoned - stake refunded',
        result_draw_sub      = 'Game over',
        result_win_sub       = 'Congratulations',
        result_lose_sub      = 'Better luck next time',
        result_pot_won       = 'You won $%s',
        result_pot_label     = 'Pot: $%s',
        result_rematch       = 'Rematch',
        result_leave         = 'Leave',
    },
}

function Locale(key, ...)
    local tbl = Strings[Config and Config.Locale or 'en'] or Strings.en
    local s = tbl[key] or Strings.en[key] or key
    if select('#', ...) > 0 then return string.format(s, ...) end
    return s
end

function LocaleTable()
    return Strings[Config and Config.Locale or 'en'] or Strings.en
end
