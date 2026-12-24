<div align="center">

![Total Blindness: a blind trait for Project Zomboid, Build 42](docs/art/social-preview-1280x640.png)

# Total Blindness

**The world is black. Click your tongue, and the echo draws it for a moment.**<br/>
**Світ чорний. Клацніть язиком, і луна на мить його намалює.**

[![Subscribe on Steam](https://img.shields.io/badge/Subscribe_on_Steam-1a9fff?style=for-the-badge&logo=steam&logoColor=white)](https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185)
[![Watch the trailer](https://img.shields.io/badge/%E2%96%B6_Watch_the_trailer-d62626?style=for-the-badge)](https://youtu.be/V3sfhQjuX-4)
![Build 42.15 and later](https://img.shields.io/badge/Project_Zomboid-Build_42.15+-1b1b1b?style=for-the-badge)
![Version 0.10.0, public beta](https://img.shields.io/badge/Beta-0.10.0-1b1b1b?style=for-the-badge)

<a href="#english"><kbd>&nbsp;&nbsp;🇬🇧&nbsp; English&nbsp;&nbsp;</kbd></a>
&nbsp;
<a href="#українською"><kbd>&nbsp;&nbsp;🇺🇦&nbsp; Українською&nbsp;&nbsp;</kbd></a>

![One click: the wave lights up the room for a moment, then it fades](docs/media/g1-click.gif)

</div>

---

## English

[Gallery](#gallery) · [First minutes](#your-first-minutes) · [How it works](#how-it-works) · [Install](#install) ·
[Questions](#questions) · [Bugs](#found-a-bug) · [Українською ↓](#українською)

A trait for **Project Zomboid, Build 42** that takes your sight away completely. Not a blur, not a dark filter: black.
You see your own character and the interface. Everything else comes from sound.

Click your tongue, and a wave runs along the floor and draws the place in white lines. A few seconds later it's gone.
**The zombies heard it too.**

And if you start with good eyes, take care of them: a character without the trait can lose an eye in the game, or both.

Single player, split-screen and servers. English and Ukrainian.

<table>
<tr>
<td width="190" align="center"><a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185"><img src="preview.png" width="170" alt="The mod's page on the Steam Workshop"></a></td>
<td>
<h3>Get it on the Steam Workshop</h3>
Free. Press <b>Subscribe</b>, and Steam downloads the mod and keeps it up to date.<br/><br/>
<a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185"><img src="https://img.shields.io/badge/Subscribe_on_Steam-1a9fff?style=for-the-badge&amp;logo=steam&amp;logoColor=white" height="40" alt="Subscribe on Steam"></a><br/><br/>
<sub>Build 42.15 and later · about 200 MB · Workshop ID <code>3860949185</code> · Mod ID <code>TotalBlindness</code></sub>
</td>
</tr>
</table>

### Gallery

<table>
<tr>
<td width="50%" align="center"><img src="docs/media/screenshots/s1-room.png" alt="A furnished room drawn in white lines after one click"><br/><b>One click</b>: a room</td>
<td width="50%" align="center"><img src="docs/media/screenshots/s2-street.png" alt="A street with a car, trees and fences in white lines"><br/><b>A street</b>: a car, trees, fences</td>
</tr>
<tr>
<td width="50%" align="center"><img src="docs/media/screenshots/s3-zombies.png" alt="Zombies with a red outline caught in the wave"><br/><b>Company</b>: zombies have a red outline</td>
<td width="50%" align="center"><img src="docs/media/screenshots/s4-self.png" alt="Your own character in black and white, with faint outlines around"><br/><b>You</b>: the one thing you always see</td>
</tr>
</table>

### Your first minutes

1. Start a new game. On the traits screen take **Total Blindness**: it gives **+12 points** and can't go with Deaf.
2. The screen is black. That's how it should be. Press **Z**.
3. Walk a little and click again. Every click is a new picture, and between them the world keeps moving.
4. Zombies near? Stop clicking and **listen**: the ones you hear show up by themselves.
5. Come back to the same places. Your character remembers them, and you'll need fewer clicks at home.

<details>
<summary><b>📍 Where the trait is</b></summary>
<br/>

It's on the list of negative traits when you create a character.

<img src="docs/media/screenshots/s9-trait-en.png" width="640" alt="The traits screen with Total Blindness chosen">

</details>

### How it works

What the game itself won't tell you. **Click a line to open it.**

<details>
<summary><b>🔊 The click</b>: what you see and what you don't</summary>
<br/>

The wave runs along the floor from your feet. The picture stays for 1.5 seconds and fades for another 1.5.

| The wave shows | The wave never shows |
|---|---|
| Walls, fences, stairs, door and window frames | Anything behind a wall or a closed door |
| Furniture, each kind in its own shape | Other floors, only the one you stand on |
| Trees, poles, bushes, stones, roads, cars | Loot on the ground and in containers |
| Zombies, people and animals | The game's normal picture |

You can click again after 0.8 seconds. A new wave draws over the old picture, so the screen doesn't blink.

</details>

<details>
<summary><b>🧟 Zombies</b>: you see where they were, not where they are</summary>
<br/>

<img src="docs/media/g2-frozen.gif" width="640" alt="Two clicks a few seconds apart: the zombies' figures jump closer">

Every click is a **snapshot**. A zombie in the picture stands still, while the real one keeps walking. The one you saw
three steps away may already be next to you.

A click is a real noise. Zombies within about **4 to 8 tiles** hear it and may come to look.

</details>

<details>
<summary><b>📈 The Echolocation skill</b>: how to see further</summary>
<br/>

The skill is in the skills panel, under **Survival**. The wave reaches **4 tiles** at level 0 and **16 tiles** at
level 10.

- Only clicks you make yourself teach. The first level takes about 50 of them.
- **Automatic clicks** (off by default) are there for comfort. They make the same noise and teach almost nothing.
- The **Keen Hearing** trait stretches both the wave and your hearing by 25%, **Hard of Hearing** cuts them by 30%.

</details>

<details>
<summary><b>🚪 Your own noise</b>: a door, a blow or a shot also lights up the place</summary>
<br/>

<img src="docs/media/screenshots/s7-fight.png" width="640" alt="A zombie falling, seen in the echo of a blow">

Loud things you do send a smaller wave from where they happen. No click needed.

| What you do | The echo reaches |
|---|---|
| Open or close a door or a window | 3 tiles |
| Smash a window | 6 tiles |
| Hammer, saw, break furniture | 3 to 8 tiles |
| Hit with a weapon, shoot | 3 to 8 tiles |
| Sit in a car with the engine running | 4 tiles around the car, all the time |

Your steps and your voice make no echo. While the engine runs, your clicks reach no further than its echo, so stop the
engine to look around.

</details>

<details>
<summary><b>👂 Hearing</b>: silhouettes and rings</summary>
<br/>

<img src="docs/media/g3-hearing.gif" width="640" alt="Zombies walking up, seen only by the sounds they make">

Sounds around you appear on the screen by themselves, without a click.

| What you see | What it means |
|---|---|
| A figure, a car, a door | You heard it clearly and you know what it is |
| Rings with a small sign | You know the kind of sound, but it is faint or far |
| Rings only | Something made a sound, and you can't tell what |

- You hear zombies up to about **14 tiles** away. One that stands still is almost silent.
- A zombie you hear stays where you **last heard it** and fades after 3 seconds of silence.
- Only your own floor: sounds from upstairs aren't shown.

</details>

<details>
<summary><b>🧠 Memory</b>: places you know stay with you</summary>
<br/>

<img src="docs/media/screenshots/s6-memory.png" width="640" alt="Faint outlines of a remembered house">

A couple of clicks or a few steps, and the place stays as **faint blue-grey outlines** even in the dark: walls, doors,
furniture, trees. Routes you walk often show as a dotted path.

- Zombies, people, loot and doors that stand open are never remembered.
- Something is gone, a wall or a sofa? Click there a few times and it fades from memory too.
- Memory belongs to the character and is saved with them.

</details>

<details>
<summary><b>📖 Learning without eyes</b>: braille, audiobooks, reading aloud</summary>
<br/>

<img src="docs/media/screenshots/s8-braille-en.png" width="640" alt="The inventory with a braille book and its tooltip">

Maps, the minimap and printed books are closed to you. There are three other ways:

- **Braille books.** Every skill book has a braille edition. They turn up where printed ones do, weigh 2 kg and can be
  read in the dark. Only a blind character can read them.
- **Audiobooks.** CDs for any CD player. Everyone within 5 tiles learns, blind or not.
- **Reading aloud.** When another player reads a skill book, stand still within **3 tiles** of them in the same room.
  There is nothing to press. The book has to suit your level.

</details>

<details>
<summary><b>👁 Losing sight</b>: any character can lose an eye</summary>
<br/>

<img src="docs/media/screenshots/s11-one-eye.png" width="640" alt="A street seen with the left eye out: that side is black">

It is rare, and it works in worlds you already play. One eye out is a **dark side**, both eyes out is Total Blindness
with the click, as with the trait.

| What happens | Chance |
|---|---|
| A zombie wounds your head | 10% |
| A blade wounds your head | 25% |
| You trip while running and fall on glass or stones | 10% |
| A car hits you | 10% |
| You drink a deadly poison | 20%, both eyes |

- A closed helmet, a hard mask or a hazmat suit takes away most of the chance. Ordinary glasses help a little, but what
  breaks them destroys the eye.
- An infected head wound can **infect an eye**. It goes blind in 3 days: antibiotics cure it, eye drops buy time.
- The health panel shows the state of each eye.

Every chance is a world setting, and one switch turns all of it off. More in [Losing sight](docs/guide/losing-sight.md).

<img src="docs/media/screenshots/s14-options-eyes-en.png" width="640" alt="The eye settings on the mod's page of the sandbox options">

</details>

<details>
<summary><b>💉 Getting sight back</b>: spoilers inside</summary>
<br/>

Blindness is meant to be for good. There are three rare ways out:

- **Optic Nerve Serum.** Only **two in the whole world**: in laboratories, military storage and, very rarely,
  pharmacy storerooms. The first works one time in four, **the second always**. You'll be Short Sighted, but you'll see.
- **Eye surgery.** Another player with **First Aid 10** operates on you in a hospital room, a medical office or a
  laboratory. They need a scalpel, tweezers, a suture needle and alcohol wipes or disinfectant. You sit or lie next to
  them. It works one time in four, and then you see as before.
- **Eye transplant.** The first two help an eye that is blind but still there. One that is gone needs a new one: cut an
  eye out of a fresh zombie with a special spoon, keep it in its container, and have that same surgeon put it in. One in
  four sees.

</details>

<details>
<summary><b>⚙️ Keys and settings</b></summary>
<br/>

| Action | Keyboard | Gamepad |
|---|---|---|
| Click | **Z** | hold **D-pad right**, pick "Echolocation click" |
| Automatic clicks on and off | in the mod's options | hold **D-pad right**, pick "Automatic echolocation" |

- **In a car** Z is the game's own key: it opens the seat window and doesn't click. The running engine lights the road
  by itself.
- **Your options:** Options › Mods › Total Blindness. The mod's language, the key, automatic clicks.
- **The world's options:** the **Total Blindness** page in the sandbox settings, 42 options: how far the wave reaches,
  how loud a click is, how easily an eye is lost, how rare the serum is. All of them are explained in [Settings](docs/guide/settings.md).

<img src="docs/media/screenshots/s10-options-en.png" width="640" alt="The mod's page in the sandbox options">

</details>

<details>
<summary><b>👥 Playing with friends</b></summary>
<br/>

Works in split-screen and on servers, and blind and sighted characters can play together. A sighted friend is useful:
they read to you, drive, and one day may operate on your eyes.

- Other players' names show through the darkness. A server can turn names off.
- Another player's blade or car can cost you an eye. A server can switch that off.
- In split-screen, one blind player closes the map for everyone on that screen.
- Setting up a server: [Multiplayer](docs/guide/multiplayer.md).

</details>

Want every number? Read the **[full player guide](docs/guide/README.md)**.

### Install

**Steam Workshop:** [subscribe to Total Blindness](https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185), turn it
on in the main menu's **Mods**, start a new game.

<details>
<summary><b>By hand, without Steam Workshop</b></summary>
<br/>

1. Download `TotalBlindness.zip` (about 200 MB) from
   [Releases](https://github.com/gxddvn/total-blindness-pzmod/releases).
2. Unzip it into the Workshop folder: `C:\Users\<you>\Zomboid\Workshop\` on Windows, `~/Zomboid/Workshop/` on macOS and
   Linux. You should get `Workshop/TotalBlindness/Contents/…`.
3. Turn on **Total Blindness** in **Mods** and start a new game.

Don't keep this copy together with a Workshop subscription: they get in each other's way.

</details>

### Questions

<details>
<summary><b>The world is darker, but not black</b></summary>
<br/>

Another mod replaces the same screen shader (`screen.frag`), ShadowZ for example. Only one of them can work, so turn
the other one off.

</details>

<details>
<summary><b>The trait isn't on the list</b></summary>
<br/>

Check that the mod is on in **Mods** and that you're making a **new** character: the trait can't be added to an old one.

</details>

<details>
<summary><b>I don't want to lose eyes</b></summary>
<br/>

Turn off **"Eyes can be hurt"** on the Total Blindness page of the sandbox options. Only the trait will blind then.

</details>

<details>
<summary><b>Can I switch the mod off in the middle of a game?</b></summary>
<br/>

Not while your character has the trait or a hurt eye. Without the mod the game doesn't know them and loads the character
only in part. If it happened, leave the world at once and switch the mod back on.
[More about it](docs/guide/troubleshooting.md#before-you-switch-the-mod-off).

</details>

<details>
<summary><b>The skill doesn't grow</b></summary>
<br/>

Automatic clicks teach almost nothing. Click yourself.

</details>

<details>
<summary><b>Does it work with Build 41?</b></summary>
<br/>

No, only Build 42, from 42.15.

</details>

### Found a bug?

Take `console.txt` from your `Zomboid` folder **before you restart the game** (a restart overwrites it) and open a
[bug report](https://github.com/gxddvn/total-blindness-pzmod/issues/new?template=bug_report.yml).
[How to find the file](docs/guide/troubleshooting.md#reporting-a-bug).

<div align="right"><a href="#total-blindness">↑ To the top</a></div>

---

## Українською

[Галерея](#галерея) · [Перші хвилини](#перші-хвилини) · [Як це працює](#як-це-працює) ·
[Встановлення](#встановлення) · [Запитання](#запитання) · [Помилки](#знайшли-помилку) · [English ↑](#english)

Риса для **Project Zomboid, Build 42**, яка повністю забирає зір. Не розмиття і не темний фільтр: чорнота. Видно лише
вашого персонажа й інтерфейс. Усе інше ви дізнаєтеся зі звуку.

Клацніть язиком, і підлогою побіжить хвиля, яка намалює все довкола білими лініями. За кілька секунд усе зникне.
**Зомбі теж це чули.**

А якщо починаєте зрячим, бережіть очі: персонаж без цієї риси теж може втратити у грі одне око або обидва.

Одиночна гра, спільний екран і сервери. Англійська та українська.

<table>
<tr>
<td width="190" align="center"><a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185"><img src="preview.png" width="170" alt="Сторінка мода в Майстерні Steam"></a></td>
<td>
<h3>Мод у Майстерні Steam</h3>
Безкоштовно. Натисніть <b>«Підписатися»</b>, і Steam сам завантажить мод та оновлюватиме його.<br/><br/>
<a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185"><img src="https://img.shields.io/badge/%D0%9F%D1%96%D0%B4%D0%BF%D0%B8%D1%81%D0%B0%D1%82%D0%B8%D1%81%D1%8F_%D0%B2_Steam-1a9fff?style=for-the-badge&amp;logo=steam&amp;logoColor=white" height="40" alt="Підписатися в Steam"></a><br/><br/>
<sub>Build 42.15 і новіші · близько 200 МБ · Workshop ID <code>3860949185</code> · Mod ID <code>TotalBlindness</code></sub>
</td>
</tr>
</table>

### Галерея

<table>
<tr>
<td width="50%" align="center"><img src="docs/media/screenshots/s1-room.png" alt="Кімната з меблями, намальована білими лініями після одного клацання"><br/><b>Одне клацання</b>: кімната</td>
<td width="50%" align="center"><img src="docs/media/screenshots/s2-street.png" alt="Вулиця з машиною, деревами й парканами в білих лініях"><br/><b>Вулиця</b>: машина, дерева, паркани</td>
</tr>
<tr>
<td width="50%" align="center"><img src="docs/media/screenshots/s3-zombies.png" alt="Зомбі з червоним контуром у хвилі"><br/><b>Компанія</b>: зомбі мають червоний контур</td>
<td width="50%" align="center"><img src="docs/media/screenshots/s4-self.png" alt="Ваш персонаж, чорно-білий, серед тьмяних обрисів"><br/><b>Ви</b>: єдине, що видно завжди</td>
</tr>
</table>

### Перші хвилини

1. Почніть нову гру. На екрані характеристик візьміть **«Повна сліпота»**: вона дає **+12 очок** і не поєднується з
   рисою «Глухий».
2. Екран чорний. Так і має бути. Натисніть **Z**.
3. Пройдіться трохи й клацніть знову. Кожне клацання дає нову картинку, а світ між ними не стоїть на місці.
4. Поруч зомбі? Не клацайте, а **слухайте**: ті, кого чути, з'являються самі.
5. Повертайтеся в ті самі місця. Персонаж їх запам'ятовує, і вдома клацати доведеться менше.

<details>
<summary><b>📍 Де шукати рису</b></summary>
<br/>

У списку негативних рис, коли створюєте персонажа.

<img src="docs/media/screenshots/s9-trait-ua.png" width="640" alt="Екран характеристик, де вибрано «Повну сліпоту»">

</details>

### Як це працює

Те, чого сама гра не пояснить. **Натисніть на рядок, щоб відкрити його.**

<details>
<summary><b>🔊 Клацання</b>: що видно, а що ні</summary>
<br/>

Хвиля біжить підлогою від ваших ніг. Картинка тримається 1,5 секунди і ще 1,5 секунди згасає.

| Хвиля показує | Хвиля ніколи не покаже |
|---|---|
| Стіни, паркани, сходи, рами дверей і вікон | Того, що за стіною чи зачиненими дверима |
| Меблі, кожен вид своєю формою | Інших поверхів, лише той, де ви стоїте |
| Дерева, стовпи, кущі, каміння, дороги, машини | Речей на підлозі та в шафах |
| Зомбі, людей і тварин | Звичайної картинки гри |

Клацнути знову можна за 0,8 секунди. Нова хвиля малює поверх старої картинки, тому екран не блимає.

</details>

<details>
<summary><b>🧟 Зомбі</b>: видно, де вони були, а не де вони зараз</summary>
<br/>

<img src="docs/media/g2-frozen.gif" width="640" alt="Два клацання з паузою: фігури зомбі перестрибують ближче">

Кожне клацання — це **знімок**. На картинці зомбі стоїть, а справжній іде далі. Той, кого ви бачили за три кроки, може
вже бути поруч.

Клацання — справжній шум. Зомбі в межах **4–8 клітинок** чують його і можуть прийти подивитися.

</details>

<details>
<summary><b>📈 Навичка «Ехолокація»</b>: як бачити далі</summary>
<br/>

Навичка є на панелі навичок, у розділі **«Виживання»**. На рівні 0 хвиля сягає **4 клітинок**, на рівні 10 —
**16 клітинок**.

- Навчають лише ті клацання, які ви робите самі. Перший рівень — це десь 50 клацань.
- **Автоматичні клацання** (спершу вимкнені) потрібні для зручності. Шумлять так само, а навчають майже нічого.
- З рисою **«Гострослухий»** хвиля і слух сягають на 25% далі, а з рисою **«Слабкослухий»** — на 30% ближче.

</details>

<details>
<summary><b>🚪 Ваш власний шум</b>: двері, удар чи постріл теж освітлюють місце</summary>
<br/>

<img src="docs/media/screenshots/s7-fight.png" width="640" alt="Зомбі падає: його видно в луні від удару">

Гучні дії пускають меншу хвилю звідти, де пролунали. Клацати не треба.

| Що ви робите | Куди сягає луна |
|---|---|
| Відчиняєте чи зачиняєте двері або вікно | 3 клітинки |
| Розбиваєте вікно | 6 клітинок |
| Стукаєте молотком, пиляєте, ламаєте меблі | від 3 до 8 клітинок |
| Б'єте зброєю, стріляєте | від 3 до 8 клітинок |
| Сидите в машині із заведеним двигуном | 4 клітинки довкола машини, постійно |

Кроки й голос луни не дають. Поки двигун працює, клацання сягають не далі за його луну, тож заглушіть його, щоб
роздивитися довкола.

</details>

<details>
<summary><b>👂 Слух</b>: силуети й кільця</summary>
<br/>

<img src="docs/media/g3-hearing.gif" width="640" alt="Зомбі підходять, і видно їх лише за звуками">

Звуки довкола з'являються на екрані самі, без клацання.

| Що ви бачите | Що це означає |
|---|---|
| Фігуру, машину, двері | Ви добре це почули і знаєте, що це |
| Кільця з маленьким знаком | Вид звуку знайомий, але він слабкий або далекий |
| Лише кільця | Щось пролунало, а що саме — невідомо |

- Зомбі чути приблизно за **14 клітинок**. Того, що стоїть, майже не чути.
- Почутий зомбі лишається там, де його **чули востаннє**, і зникає після 3 секунд тиші.
- Лише ваш поверх: звуків згори чи знизу не видно.

</details>

<details>
<summary><b>🧠 Пам'ять</b>: знайомі місця лишаються з вами</summary>
<br/>

<img src="docs/media/screenshots/s6-memory.png" width="640" alt="Тьмяні обриси будинку, який персонаж пам'ятає">

Кілька клацань чи кроків, і місце лишається **тьмяними сіро-блакитними обрисами** навіть у темряві: стіни, двері,
меблі, дерева. Маршрути, якими ви часто ходите, видно пунктиром.

- Зомбі, людей, речей і відчинених дверей пам'ять не тримає.
- Щось зникло, стіна чи диван? Клацніть там кілька разів, і воно зітреться з пам'яті.
- Пам'ять належить персонажу і зберігається разом із ним.

</details>

<details>
<summary><b>📖 Навчання без очей</b>: шрифт Брайля, аудіокниги, читання вголос</summary>
<br/>

<img src="docs/media/screenshots/s8-braille-ua.png" width="640" alt="Інвентар із книгою шрифтом Брайля та її описом">

Мапи, мінімапа й друковані книги вам недоступні. Є три інші способи:

- **Книги шрифтом Брайля.** Таке видання має кожна книга навичок. Трапляються там само, де й друковані, важать 2 кг і
  читаються в темряві. Прочитати їх може лише незрячий персонаж.
- **Аудіокниги.** Компакт-диски для будь-якого програвача. Навчаються всі в межах 5 клітинок, зрячі теж.
- **Читання вголос.** Коли інший гравець читає книгу навичок, станьте не далі ніж за **3 клітинки** від нього в тій
  самій кімнаті й не рухайтеся. Натискати нічого не треба. Книга має підходити вам за рівнем.

</details>

<details>
<summary><b>👁 Втрата зору</b>: око може втратити будь-який персонаж</summary>
<br/>

<img src="docs/media/screenshots/s11-one-eye.png" width="640" alt="Вулиця, коли ліве око не бачить: з того боку чорнота">

Трапляється це рідко і працює у світах, де ви вже граєте. Одне око — це **темний бік**, обидва — повна сліпота з
клацанням, як від риси.

| Що сталося | Шанс |
|---|---|
| Зомбі поранив голову | 10% |
| Лезо поранило голову | 25% |
| Ви перечепилися на бігу і впали на скло чи каміння | 10% |
| Вас збила машина | 10% |
| Ви випили смертельну отруту | 20%, обидва ока |

- Закритий шолом, тверда маска чи захисний костюм забирають більшу частину шансу. Звичайні окуляри трохи допомагають,
  але те, що їх розбиває, нищить око.
- Від зараженої рани на голові може **заразитися й око**. За 3 дні воно осліпне: антибіотики його вилікують, а очні
  краплі дадуть час.
- Стан кожного ока видно на панелі здоров'я.

Кожен шанс змінюється в налаштуваннях світу, а один перемикач вимикає все. Докладніше:
[Losing sight](docs/guide/losing-sight.md) (англійською).

<img src="docs/media/screenshots/s14-options-eyes-ua.png" width="640" alt="Параметри про очі на сторінці мода в налаштуваннях пісочниці">

</details>

<details>
<summary><b>💉 Як повернути зір</b>: усередині спойлери</summary>
<br/>

Сліпота задумана назавжди. Є три рідкісні способи:

- **Сироватка для зорового нерва.** Лише **дві на весь світ**: у лабораторіях, на військових складах і зовсім рідко на
  складах аптек. Перша діє в одному випадку з чотирьох, **друга завжди**. Ви станете короткозорим, але бачитимете.
- **Операція на очах.** Її робить інший гравець із **першою допомогою 10** у лікарняній палаті, медичному кабінеті чи
  лабораторії. Потрібні скальпель, пінцет, хірургічна голка і спиртові серветки або дезінфікуючий засіб. Ви сидите чи
  лежите поруч. Вдається в одному випадку з чотирьох, і тоді ви бачите, як раніше.
- **Пересадка ока.** Перші два способи допомагають оку, яке осліпло, але лишилося на місці. Якщо ока немає, потрібне
  нове: виріжте його у свіжого зомбі спеціальною ложкою, тримайте в контейнері, і той самий хірург його пересадить.
  Бачитиме одне з чотирьох.

</details>

<details>
<summary><b>⚙️ Клавіші й налаштування</b></summary>
<br/>

| Дія | Клавіатура | Геймпад |
|---|---|---|
| Клацнути | **Z** | утримуйте **хрестовину праворуч**, оберіть «Клацання ехолокації» |
| Увімкнути чи вимкнути автоматичні клацання | у налаштуваннях мода | утримуйте **хрестовину праворуч**, оберіть «Автоматична ехолокація» |

- **У машині** Z лишається клавішею гри: відкриває вікно сидінь і не клацає. Дорогу освітлює луна заведеного двигуна.
- **Ваші налаштування:** Налаштування › Моди › Total Blindness. Мова мода, клавіша, автоматичні клацання.
- **Налаштування світу:** сторінка **Total Blindness** у налаштуваннях пісочниці, 42 параметри: як далеко сягає хвиля,
  наскільки гучне клацання, як легко втратити око, як рідко трапляється сироватка. Усі описано на сторінці
  [Settings](docs/guide/settings.md) (англійською).

<img src="docs/media/screenshots/s10-options-ua.png" width="640" alt="Сторінка мода в налаштуваннях пісочниці">

</details>

<details>
<summary><b>👥 Гра з друзями</b></summary>
<br/>

Працює на спільному екрані й на серверах, незрячі та зрячі персонажі можуть грати разом. Зрячий друг стане в пригоді:
почитає вголос, повезе машиною, а колись, може, і прооперує вам очі.

- Імена інших гравців видно крізь темряву. Сервер може їх вимкнути.
- Лезо чи машина іншого гравця може коштувати вам ока. Сервер може це вимкнути.
- На спільному екрані один незрячий гравець закриває мапу всім, хто грає на цьому екрані.
- Як налаштувати сервер: [Multiplayer](docs/guide/multiplayer.md) (англійською).

</details>

Потрібні всі подробиці? Вони в **[повному посібнику гравця](docs/guide/README.md)** (англійською).

### Встановлення

**Майстерня Steam:** [підпишіться на Total Blindness](https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185),
увімкніть його в розділі **«Моди»** головного меню і почніть нову гру.

<details>
<summary><b>Вручну, без Майстерні Steam</b></summary>
<br/>

1. Завантажте `TotalBlindness.zip` (близько 200 МБ) зі сторінки
   [Releases](https://github.com/gxddvn/total-blindness-pzmod/releases).
2. Розпакуйте в теку Workshop: `C:\Users\<ви>\Zomboid\Workshop\` у Windows, `~/Zomboid/Workshop/` у macOS і Linux. Має
   вийти `Workshop/TotalBlindness/Contents/…`.
3. Увімкніть **Total Blindness** у розділі **«Моди»** і почніть нову гру.

Не тримайте цю копію разом із підпискою в Майстерні: вони заважають одна одній.

</details>

### Запитання

<details>
<summary><b>Світ темніший, але не чорний</b></summary>
<br/>

Інший мод замінює той самий шейдер екрана (`screen.frag`), наприклад ShadowZ. Працювати може лише один із них, тому
вимкніть інший.

</details>

<details>
<summary><b>Риси немає у списку</b></summary>
<br/>

Перевірте, що мод увімкнено в розділі **«Моди»** і що ви створюєте **нового** персонажа: старому цю рису не додати.

</details>

<details>
<summary><b>Не хочу втрачати очі</b></summary>
<br/>

Вимкніть **«Очі можна втратити»** на сторінці Total Blindness у налаштуваннях пісочниці. Тоді зір забиратиме лише
риса.

</details>

<details>
<summary><b>Чи можна вимкнути мод посеред гри?</b></summary>
<br/>

Не вимикайте, поки персонаж має цю рису або пошкоджене око. Без мода гра їх не знає і завантажує персонажа лише
частково. Якщо так сталося, одразу вийдіть зі світу й увімкніть мод знову.
[Докладніше](docs/guide/troubleshooting.md#before-you-switch-the-mod-off) (англійською).

</details>

<details>
<summary><b>Навичка не росте</b></summary>
<br/>

Автоматичні клацання майже нічого не навчають. Клацайте самі.

</details>

<details>
<summary><b>Чи працює мод на Build 41?</b></summary>
<br/>

Ні, лише на Build 42, починаючи з 42.15.

</details>

### Знайшли помилку?

Заберіть `console.txt` із теки `Zomboid` **до перезапуску гри** (після перезапуску файл перезаписується) і створіть
[звіт про помилку](https://github.com/gxddvn/total-blindness-pzmod/issues/new?template=bug_report.yml). Писати можна
українською. [Де шукати файл](docs/guide/troubleshooting.md#reporting-a-bug) (англійською).

<div align="right"><a href="#total-blindness">↑ Нагору</a></div>

---

## For developers

<details>
<summary><b>Running from the repository, packaging, documents</b></summary>
<br/>

The game loads the mod straight from this repository placed in (or linked into) `Zomboid/Workshop/`. There is no
build step. On macOS, link the repo:

```bash
ln -s /path/to/total-blindness-pzmod ~/Zomboid/Workshop/TotalBlindness
```

On Windows, clone the repo into the Workshop folder:

```powershell
cd $env:USERPROFILE\Zomboid\Workshop
git clone -b dev https://github.com/gxddvn/total-blindness-pzmod.git TotalBlindness
```

Details, including the `-debug` launch option: [docs/development.md](docs/development.md). To hand the mod to
another player, or to test a hosted game, build a clean copy: `python3 tools/package.py --zip` writes
`build/TotalBlindness/` (a Workshop item) and `build/TotalBlindness.zip` ([Packaging](docs/development.md#packaging)).

| Doc | What's in it |
|---|---|
| [design.md](docs/design.md) | The gameplay idea and design decisions |
| [phases.md](docs/phases.md) | Roadmap and status |
| [architecture.md](docs/architecture.md) | Layout, modules, rules, identifiers |
| [game-api.md](docs/game-api.md) | Every game API used, with evidence |
| [technical-research.md](docs/technical-research.md) | Feasibility and chosen approaches |
| [development.md](docs/development.md) | Setup, checks, conventions |
| [testing.md](docs/testing.md) | In-game test procedures |
| [troubleshooting.md](docs/troubleshooting.md) | Logs and common problems, in depth |
| [release.md](docs/release.md) | The release plan and its status |
| [master-spec.md](docs/master-spec.md) | The original brief |

</details>

## License

Code and original art: MIT, see [LICENSE](LICENSE). Files generated from Project Zomboid's own models, scripts
and translations are not covered by it; [NOTICE.md](NOTICE.md) lists them. Please don't reupload the mod to the
Steam Workshop: for a server or a modpack, add the original Workshop item or a collection that includes it.

*Будь ласка, не перезаливайте мод у Майстерню Steam: для сервера чи збірки додайте оригінал або колекцію з ним.*

<div align="center"><sub>An unofficial fan-made mod. Project Zomboid belongs to The Indie Stone.</sub></div>
