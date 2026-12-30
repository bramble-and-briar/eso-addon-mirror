-- Additional localized hints for errors originating in Daily Tamriel.
-- The native ESO error event/dialog and original error string are untouched.
local TN = TamrielNavigator
local hints = {
    en = {
        nilcall="The code tried to call a function that was not available.",
        nilindex="The code tried to access data that was missing.",
        arithmetic="A calculation received a value of the wrong type or a missing value.",
        compare="The code tried to compare incompatible values.",
        argument="A function received an invalid or missing argument.",
        syntax="Lua could not interpret this part of the code.",
        stack="Too many nested calls or recursive calls were made.",
        unknown="Unexpected Lua error. Please include the original error report when reporting this issue.",
    },
    ru = {
        nilcall="Код попытался вызвать недоступную функцию.",
        nilindex="Код попытался обратиться к отсутствующим данным.",
        arithmetic="Вычисление получило значение неверного типа или пустое значение.",
        compare="Код попытался сравнить несовместимые значения.",
        argument="Функция получила неверный или отсутствующий аргумент.",
        syntax="Lua не смог обработать этот участок кода.",
        stack="Выполнено слишком много вложенных или рекурсивных вызовов.",
        unknown="Неожиданная ошибка Lua. Приложите исходный отчёт при сообщении об ошибке.",
    },
    de = {
        nilcall="Der Code hat versucht, eine nicht verfügbare Funktion aufzurufen.",
        nilindex="Der Code hat versucht, auf fehlende Daten zuzugreifen.",
        arithmetic="Eine Berechnung erhielt einen fehlenden Wert oder einen falschen Datentyp.",
        compare="Der Code hat versucht, inkompatible Werte zu vergleichen.",
        argument="Eine Funktion erhielt ein ungültiges oder fehlendes Argument.",
        syntax="Lua konnte diesen Codeabschnitt nicht interpretieren.",
        stack="Es wurden zu viele verschachtelte oder rekursive Aufrufe ausgeführt.",
        unknown="Unerwarteter Lua-Fehler. Bitte sende den ursprünglichen Fehlerbericht mit.",
    },
    fr = {
        nilcall="Le code a tenté d’appeler une fonction indisponible.",
        nilindex="Le code a tenté d’accéder à des données absentes.",
        arithmetic="Un calcul a reçu une valeur absente ou d’un type incorrect.",
        compare="Le code a tenté de comparer des valeurs incompatibles.",
        argument="Une fonction a reçu un argument incorrect ou manquant.",
        syntax="Lua n’a pas pu interpréter cette partie du code.",
        stack="Trop d’appels imbriqués ou récursifs ont été effectués.",
        unknown="Erreur Lua inattendue. Joignez le rapport d’erreur original lors du signalement.",
    },
    es = {
        nilcall="El código intentó llamar a una función no disponible.",
        nilindex="El código intentó acceder a datos que faltaban.",
        arithmetic="Un cálculo recibió un valor ausente o de un tipo incorrecto.",
        compare="El código intentó comparar valores incompatibles.",
        argument="Una función recibió un argumento inválido o ausente.",
        syntax="Lua no pudo interpretar esta parte del código.",
        stack="Se realizaron demasiadas llamadas anidadas o recursivas.",
        unknown="Error de Lua inesperado. Adjunta el informe original al comunicar el problema.",
    },
    ja = {
        nilcall="利用できない関数を呼び出そうとしました。",
        nilindex="存在しないデータにアクセスしようとしました。",
        arithmetic="計算に型が異なる値、または存在しない値が渡されました。",
        compare="互換性のない値を比較しようとしました。",
        argument="関数に無効な引数が渡されたか、引数が不足しています。",
        syntax="Lua がコードのこの部分を解釈できませんでした。",
        stack="入れ子または再帰の呼び出しが多すぎます。",
        unknown="予期しない Lua エラーです。報告時に元のエラー情報を添付してください。",
    },
    zh = {
        nilcall="代码试图调用一个不可用的函数。",
        nilindex="代码试图访问不存在的数据。",
        arithmetic="计算收到了缺失的值或类型不正确的值。",
        compare="代码试图比较不兼容的值。",
        argument="函数收到了无效或缺失的参数。",
        syntax="Lua 无法解析这部分代码。",
        stack="嵌套调用或递归调用次数过多。",
        unknown="发生意外的 Lua 错误。报告问题时请附上原始错误报告。",
    },
}
local function classify(message)
    if message:find("attempt to call",1,true) and message:find("nil",1,true) then return "nilcall" end
    if message:find("attempt to index",1,true) and message:find("nil",1,true) then return "nilindex" end
    if message:find("arithmetic",1,true) then return "arithmetic" end
    if message:find("attempt to compare",1,true) then return "compare" end
    if message:find("bad argument",1,true) or message:find("invalid argument",1,true) then return "argument" end
    if message:find("syntax error",1,true) or message:find("unexpected symbol",1,true) then return "syntax" end
    if message:find("stack overflow",1,true) then return "stack" end
    return "unknown"
end
local function describe(original)
    -- Attribute only the leading error location, never another add-on's stack.
    if type(original)~="string" then return end
    local line=original:match("^[^\r\n]+")
    if not line then return end
    local path=line:lower():gsub("\\","/")
    local file,number,message=path:match("^%s*user:/addons/tamrielnavigator/([%w_]+%.lua):(%d+):%s*(.*)$")
    if not file then file,number,message=path:match("^%s*addons/tamrielnavigator/([%w_]+%.lua):(%d+):%s*(.*)$") end
    if not file then file,number,message=path:match("^%s*tamrielnavigator/([%w_]+%.lua):(%d+):%s*(.*)$") end
    if not file then return end
    local category=classify(message)
    local language=hints[TN.language] or hints.en
    return file..":"..number,category,language[category]
end
-- Limit only duplicate *explanations*; ESO continues receiving every error.
local recent,count={},0
local function onError(_,original)
    local location,category,hint=describe(original)
    if not location then return end
    local now=GetGameTimeMilliseconds()
    local key=location..":"..category
    local last=recent[key]
    if last and now>=last and now-last<5000 then return end
    if not last then
        if count>=128 then recent,count={},0 end
        count=count+1
    end
    recent[key]=now
    d("Daily Tamriel ["..location.."]: "..hint)
end
EVENT_MANAGER:RegisterForEvent(TN.name.."ErrorExplain",EVENT_LUA_ERROR,onError)
