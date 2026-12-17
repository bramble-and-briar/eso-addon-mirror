-- Chat: the game's gamepad chat menu (its scene "gamepadChatMenu", the object CHAT_MENU_GAMEPAD), as far as the
-- add-on goes back to a message of its history. Read and called through the game's own object, by the fields and
-- methods its source names (ingame/chatsystem/gamepad/chatmenu_gamepad.lua, interactivechatlog_gamepad.lua,
-- libraries/zo_gamepadlinks/zo_gamepadlinks.lua). Nothing is held per message: where the cursor stood is read at a
-- press, two numbers, and given back once.
--
--   Chat.SCENE                  "gamepadChatMenu"
--   Chat.Spot() -> id, link     where the history's cursor stands now: the message's own id (data.id, given as the
--                               game adds it: chatmenu_gamepad.lua:254-268) and which of its links the tooltip
--                               shows (the D-pad's step through them: ZO_GamepadLinks' currentLinkIndex,
--                               zo_gamepadlinks.lua:314-346); nil where the cursor is not in the history (the text
--                               input has it)
--   Chat.Return(id, link) -> at, of   for the chat shown again after a screen opened from it: its own showing
--                               puts the cursor in the text input (chatmenu_gamepad.lua:191-207), so the cursor is
--                               put back on that message as the game puts it on a message of a link clicked
--                               (SelectMessageEntryByLinkInternal, :519-535: the history's focus, then the list's
--                               index), and on that link by the D-pad's own step (ShowNextLink). Returns the link
--                               shown and how many the message holds; nil where the message has left the history
--                               (it keeps 200: :271-274) or the chat is not on show
local GM = GuildMarket

local Chat = {}

Chat.SCENE = "gamepadChatMenu"

local function Menu()
  local chat = rawget(_G, "CHAT_MENU_GAMEPAD")
  return type(chat) == "table" and chat or nil
end

function Chat.Spot()
  local chat = Menu()
  local target = chat and chat.chatEntryPanelFocalArea:IsFocused() and chat.list:GetTargetData() or nil
  if not (target and target.data) then
    return nil
  end
  return target.data.id, chat.activeLinks.currentLinkIndex
end

function Chat.Return(id, link)
  local chat = Menu()
  if not (chat and chat.scene:GetState() == SCENE_SHOWN) then
    return nil
  end
  local entries, at = chat.messageEntries, nil
  for i = #entries, 1, -1 do
    if entries[i].data.id == id then
      at = i
      break
    end
  end
  if not at then
    return nil
  end
  local links = chat.activeLinks
  links:ResetLinks()
  chat:ActivateFocusArea(chat.chatEntryPanelFocalArea)
  chat.list:SetSelectedIndex(at)
  for _ = 2, math.min(link, links:GetNumLinks()) do
    links:ShowNextLink()
  end
  return links.currentLinkIndex, links:GetNumLinks()
end

GM.Chat = Chat
