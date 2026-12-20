-- UsefulPlatesAndTooltips: русские тексты для TriggerGlow.
-- Copyright (c) 2026 Ironship. GPL-3.0-or-later, см. LICENSE.

local _, BIT = ...

BIT.RegisterLocale("ruRU", {
  ["Glow"] = "Свечение",
  ["Trigger glow"] = "Свечение кнопок",
  ["A glow on the action bar button of a spell whose moment has come: Execute and Hammer of Wrath at low target health, Divine Grace for a hurt friend, Overpower, Revenge and the other reactive spells when the game says they can be cast, Dispel Magic and Cure Disease when the target has something to remove (experimental)."] =
    "Подсветка кнопки заклинания в подходящий момент: «Казнь» и «Молот гнева» при низком здоровье цели, «Божественная милость» для раненого союзника, «Превосходство», «Реванш» и другие ответные способности, когда они доступны, а также «Рассеивание заклинаний» и «Излечение болезни» при наличии снимаемого эффекта (экспериментально).",
  ["Glows the button of a spell while it is the right moment to use it. The target's health may be hidden in a fight; the client's own comparison is used then."] =
    "Подсвечивает кнопку заклинания, пока настал подходящий момент. В бою здоровье цели может быть скрыто — тогда используется встроенное сравнение клиента.",
  ["Settings"] = "Настройки",
  ["Lethal spells (%d)"] = "Смертельные заклинания (%d)",
  ["TriggerGlow sample"] = "Пример TriggerGlow",
  ["A glow on an action button"] = "Свечение на кнопке действия",
  ["TriggerGlow: test glow on %d button(s) for %d seconds."] =
    "TriggerGlow: тестовое свечение на %d кнопках на %d сек.",
  ["Found on your action bars at run time; its damage is priced from the client's text."] =
    "Найдено на ваших панелях во время работы; урон рассчитывается по тексту клиента.",
  ["Glows while the target's health is at or below the damage of this spell. %d ranks (spell ids %d to %d) share this switch. English name: %s."] =
    "Светится, пока здоровье цели не превышает урон этого заклинания. %d уровней (ID от %d до %d) используют один переключатель. Английское название: %s.",

  -- разделы и подписи
  ["WHICH SPELLS"] = "КАКИЕ ЗАКЛИНАНИЯ",
  ["LETHAL DAMAGE"] = "СМЕРТЕЛЬНЫЙ УРОН",
  ["THE WINDOW"] = "ПОРОГ СРАБАТЫВАНИЯ",
  ["THE GLOW"] = "СВЕЧЕНИЕ",
  ["ALL LETHAL SPELLS"] = "ВСЕ СМЕРТЕЛЬНЫЕ ЗАКЛИНАНИЯ",
  ["OTHER SPELLS FOUND ON YOUR BARS"] = "ДРУГИЕ ЗАКЛИНАНИЯ НА ПАНЕЛЯХ",
  ["Execute-type"] = "Добивание",
  ["Heal"] = "Исцеление",
  ["Reactive"] = "Ответные",
  ["Dispel"] = "Рассеивание",
  ["Lethal"] = "Смертельный",
  ["Blizzard proc glow"] = "Свечение проков Blizzard",
  ["Pulsing border"] = "Пульсирующая рамка",
  ["Blizzard gold (no tint)"] = "Золотой Blizzard (без оттенка)",
  ["Low end of the damage range"] = "Нижняя граница урона",
  ["Middle of the damage range"] = "Средний урон",
  ["Reactive spells"] = "Ответные способности",
  ["Dispel and cure spells"] = "Рассеивание и снятие эффектов",
  ["Glow when a spell would kill"] = "Подсвечивать, если заклинание убьёт цель",
  ["Damage counted"] = "Учитываемый урон",
  ["Only once the target is hurt"] = "Только по раненой цели",
  ["Execute window"] = "Порог добивания",
  ["Friend heal window"] = "Порог исцеления союзника",
  ["Only when it can be cast"] = "Только если хватает ресурса",
  ["Only in combat"] = "Только в бою",
  ["Style"] = "Стиль",
  ["Execute-type color"] = "Цвет добивания",
  ["Heal color"] = "Цвет исцеления",
  ["Reactive color"] = "Цвет ответных",
  ["Dispel color"] = "Цвет рассеивания",
  ["Lethal damage color"] = "Цвет смертельного урона",
  ["Glow size"] = "Размер свечения",
  ["Simulate on my bars"] = "Проверить на моих панелях",
  ["Glow 6 s"] = "Свечение 6 с",
  ["What the game says"] = "Что сообщает игра",
  ["Debug lines in chat"] = "Отладка в чате",
  ["All spells on"] = "Все заклинания вкл.",
  ["All spells off"] = "Все заклинания выкл.",
  ["Switch on"] = "Включить",
  ["Switch off"] = "Выключить",
  ["This class"] = "Этот класс",
  ["All on / all off"] = "Все вкл. / выкл.",
})
