# Durable Dispatch: setup, click by click

This page is for you if you do not work with computers all day. There are two ways. Each step says why it is there, what to click, and how you see that it worked.

- **The short way (about 5 minutes):** do step 4 and step 5. Then do step 8 with `/ddsetup short` in place of `/ddsetup`. Claude tests your computer and names only the steps that are missing. Take this way when Claude works with your files already, or when you want to try it first.
- **The full way (15 to 30 minutes, and Windows updates can add more):** do all steps in this order. Take it on a new computer, or when you want to see every setting.

You need Windows 11, the Claude desktop app and a paid Claude plan (Pro or higher). The plugin costs nothing.

> **Before you start.** Durable Dispatch is EXPERIMENTAL. Do not use it for production code. You get it as it is, with no warranty and with no guarantee of support, and the author is not liable for a loss or a damage, as far as the law allows ([NOTICE.md](NOTICE.md)). **Make a backup first:** copy all files that you cannot afford to lose to another place, for example a USB stick. The undo of the plugin does not replace a backup.

To copy a line from this page, move the mouse over the box with the line and click the copy picture at its right side. To put it in, press Ctrl and V together.

The pictures are drawings of the Claude app. A red frame shows where to click. Your app can look a little different, but the words on the buttons are the same.

| Step | What | Necessary? |
|---|---|---|
| 1 | Update Windows, your apps and Claude | Yes |
| 2 | Turn on the Virtual Machine Platform | Yes |
| 3 | WSL and Git for Windows (Bash) | Extra |
| 4 | Install the plugin | Yes |
| 5 | Make the folder `Durable-Dispatch` | Yes |
| 6 | Two settings of the Claude app | Yes |
| 7 | Restart Windows | Yes |
| 8 | Type `/ddsetup`, then `/ddhelp` | Yes |

## Step 1: update Windows, your apps and Claude

**Why:** the plugin uses new parts of the Claude app and of Windows. In an old version, they can be missing.

**Windows**

1. Press the Windows key, type `check for updates` and press Enter.
2. Click **Check for updates**.
3. When you see updates, click **Install all** or **Download & install**. If Windows wants a restart, you can wait for step 7.

*It worked when* Windows says `You're up to date`, or that only a restart is missing.

**The apps of the Microsoft Store**

1. Press the Windows key, type `store` and press Enter.
2. At the bottom left, click **Downloads** (in older versions: **Library**).
3. Click **Check for updates** (in older versions: **Get updates**). If you see **Update all**, click it.

*It worked when* no app waits for an update any more.

**Claude**

1. Open the Claude app.
2. Click the menu button with the three lines at the top left, then **Help**, then **Check for Updates**.
3. If Claude found a new version, it offers a restart of the app: accept it. If nothing happens, you have the newest version.
4. If the entry **Check for Updates** is not there, your Claude comes from the Store, and the Store updated it already.

## Step 2: turn on the Virtual Machine Platform

**Why:** Claude does its work on your computer in a small, closed Linux machine. Windows can start this machine only when the feature **Virtual Machine Platform** is on. Without it, Claude cannot save your files for an undo.

1. Press the Windows key and R together. A small window with the name **Run** opens.
2. Type `optionalfeatures` and press Enter. A list opens. It can need a minute to fill.
3. Look for **Virtual Machine Platform**. The list is in the order of the alphabet.
4. If the box has a check mark, all is good: click **Cancel** and go to step 3.
5. If the box is empty, click it, then click **OK**. Windows works for some minutes.
6. Then Windows offers a restart. Click `Don't restart`, because step 7 does it.

*It worked when* the box has a check mark. Change nothing else in this list.

**Do you like commands better?** Then use these in place of the list. If you used the list, skip them. Open PowerShell as administrator: press the Windows key, type `powershell`, click **Run as administrator** at the right side, and click **Yes**. The first two lines only look: you want to see `State : Enabled` and two services with the names `hns` and `vmcompute`. The third line turns the feature on:

```
Get-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform
Get-Service vmcompute, hns
Enable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform -All -NoRestart
```

## Step 3 (extra): WSL and Git for Windows

**Why it is extra:** the script of the plugin needs a Linux tool with the name Bash. In a normal chat, the Linux machine of the app has it already, so you can skip this step. Do it when you want to be ready for each case:

| What | You need it when |
|---|---|
| WSL (a Linux inside Windows) | the Linux machine of the app does not start after step 2 and a restart. The command below turns on the necessary Windows features again, and one user reported that this was the repair. Also when you want to use Linux programs yourself |
| Git for Windows (brings Bash to Windows) | you use the **Code** tab of the Claude app with files on this computer. Such a session has no Bash without it |

**WSL**

1. Open PowerShell as administrator (press the Windows key, type `powershell`, click **Run as administrator**, click **Yes**).
2. Copy this line, put it in, and press Enter. The download can take 10 minutes:

   ```
   wsl --install
   ```

3. After the restart in step 7, a black window can open and ask for a new user name and a password. Invent both, with small letters for the name. You do not see the password while you type it. That is normal. Write both down.

*It worked when* this line shows a name such as `Ubuntu`: `wsl --list`

**Git for Windows**

1. Open the page https://git-scm.com/downloads/win and click the link at the top to download it.
2. Open the file. Click **Next** on each page, then **Install**, then **Finish**. You do not need to change anything.

*It worked when* you find **Git Bash** in the Start menu.

## Step 4: install the plugin

**Why:** a plugin is a set of instructions for Claude. You name the place where it is, so that the app can get it now and find new versions later.

1. Open the Claude desktop app on your Windows computer, because you will use the plugin there. Click **Plugins** in the bar at the left side.
2. Click **Add** at the top right, then **Add marketplace**.

   ![The menu of the button Add, with the entry Add marketplace](assets/setup/1-add-marketplace.svg)

3. Click **Add from a repository**.

   ![The window Add marketplace, with the entry Add from a repository](assets/setup/2-add-from-a-repository.svg)

4. Copy this line, click the field **Select a repository**, and put it in:

   ```
   https://github.com/rsilverblood/Durable-Dispatch-Plugin
   ```

5. A list opens below the field. Click the line that shows this address. The word **Use** can stand in front of it.

   ![The list below the field, with the address of the repository](assets/setup/3-choose-the-repository.svg)

6. Look that **Sync automatically** is on (blue). Then you get new versions without any work. Click **Sync**.

   ![The address, the blue switch Sync automatically, and the button Sync](assets/setup/4-sync.svg)

7. Type `Durable Dispatch` into the search field of the Plugins page. Click the plugin **Durable Dispatch**, and add it. A second one with the name **Durable Dispatch Autosave** can stand beside it. Leave it out: it is an experimental extra for the Code tab, and normal chats do not need it.

*It worked when* you see Durable Dispatch under **Your plugins** in the desktop app on this computer. The app shows a picture of a plug and not the icon of the plugin. That is normal.

**Is it up to date?** Do the first part of "How to update the plugin later" (near the end of this page).

## Step 5: make the folder for the records

**Why:** the plugin writes down each step and saves your old files in this folder. A chat can end at any time, but this folder stays on your computer. You make it yourself, because Claude has no access to the place where it goes.

1. Press the Windows key and R together.
2. Copy this line, put it in, and press Enter. A window with your folders opens (Documents, Downloads and others):

   ```
   %USERPROFILE%
   ```

3. Right-click an empty place in that window. Click **New**, then **Folder**. (Or press Ctrl, Shift and N together.)
4. Type this name and press Enter:

   ```
   Durable-Dispatch
   ```

*It worked when* the folder is there with exactly this name: two capital letters and a dash, no space. Do not put it into Documents or on the Desktop, because OneDrive can move files away from there.

## Step 6: two settings of the Claude app

Open the settings first: click your name at the bottom left of the Claude app, then **Settings**.

**Trust the folder**

**Why:** the plugin uses this folder in almost each chat that changes files. When you trust it, the app asks you less often. Trust only folders in which Claude may change files at any time.

1. In the list at the left, click **Desktop app**.
2. Go down to **Trusted folders** and click **Manage** at the right side.

   ![The settings, with Desktop app at the left and the button Manage beside Trusted folders](assets/setup/8-trusted-folders.svg)

3. Click **Add folder**. A window for the choice of a folder opens.

   ![The window Trusted folders, with the button Add folder below the list and the button Done at the right](assets/setup/9-add-folder.svg)

4. Click the long field with the path at the top of that window. Copy this line, put it in, and press Enter:

   ```
   %USERPROFILE%\Durable-Dispatch
   ```

5. Click **Select Folder**, then **Done**.

*It worked when* the folder is in the list under **Trusted folders**.

**A trusted folder is not in a new chat by itself.** You still add it to each chat (step 8). If the app asks you to allow a trusted folder again, add it one more time in this list.

**Let Claude work with files**

**Why:** plugins and skills need this switch. It is mostly on already.

1. In the list at the left, click **Capabilities**.
2. Look at **Create and edit files**. If the switch is not blue, click it.

   ![The settings, with Capabilities at the left and the blue switch Create and edit files](assets/setup/6-create-and-edit-files.svg)

*It worked when* the switch is blue.

## Step 7: restart Windows

**Why:** Windows starts the feature from step 2 only after a restart, and the updates finish then too.

1. Click the Start button, then the power button.
2. Click **Restart**. If you see **Update and restart**, take that one.

Do not use **Shut down**. After it, a part of the feature can stay asleep.

## Step 8: the first chat, `/ddsetup` and then `/ddhelp`

**Why:** `/ddsetup` puts the script of the plugin into the folder, checks each point of this page with you, and, in a first setup, sets the values that fit your plan. `/ddhelp` then shows what you can do with it.

1. Open the Claude app and start a new chat. It must be a regular chat: when you see **Incognito chat** at the top, close it and start another one.
2. In the message box, click **+**, then **Add folder**. Choose `Durable-Dispatch`, as in step 6. If the app asks, click **Allow**.
3. Do the same with the folder of your project, for example the folder with the files of your website. If you have no project yet, make a folder `test` in Documents and add it.
4. Type this and press Enter:

   ```
   /ddsetup
   ```

   For the short way, type `/ddsetup short`. It asks one question and shows no list of settings.

   Did you do this setup before? Then Claude finds it, keeps all your values, and asks only what you want to do now.

5. Answer the questions. Claude asks which plan you have: **Settings**, **Billing** shows it. Claude changes only what you allow.
6. Claude shows a card with a line for your instructions. Click **Apply**. With this line, Claude uses the plugin in each new chat. You find the line later in the settings, under **Your Claude**, **Instructions**. If no card shows, write it there yourself. The words can be a little different from the picture:

   ![The settings, with Your Claude at the left and the line for the plugin in the field Instructions](assets/setup/7-instructions.svg)

7. When the setup is done, type this and press Enter:

   ```
   /ddhelp
   ```

*It worked when* Claude says that the setup is done. To try it, say: `Make a file hello.txt in my project with the word hello.` Then say: `Change hello to goodbye.` Then say: `Undo the last change.` The file says hello again.

**If the app does not know `/ddsetup`**, write these sentences:

```
Set up Durable Dispatch and go through every setting with me. Also add this line to my instructions for Claude: Use the durable-dispatch skill at the start of every session.
```

## In each later chat

- Start a regular chat, and not an incognito chat.
- Add the two folders again with **+** and **Add folder**, or click **Allow** when Claude asks.
- Keep the computer on and the Claude app open while Claude works with your files.

## How to update the plugin later

**Why:** a new version repairs faults and adds functions. It has two parts: the plugin in the Claude app, and its script in your folder `Durable-Dispatch`. With **Sync automatically** (step 4), the first part can come by itself.

**The plugin**

1. In the Claude desktop app, click **Plugins**, then **Durable Dispatch**. Its page opens.
2. Click the button with the three dots, then **Check for updates**.

   ![The page of the plugin, with the button with three dots and the entry Check for updates](assets/setup/5-check-for-updates.svg)

3. If the button **Update** is bright, click it. If it stays gray, you have the newest version.
4. Look at **Version** at the bottom of that page. The newest version is at the top of the [page of the versions](https://github.com/rsilverblood/Durable-Dispatch-Plugin/releases).

Do not click **Remove**: it takes the plugin out.

**The script on your computer**

1. Start a new regular chat, because a chat keeps the version with which it started.
2. Add the folder `Durable-Dispatch` with **+** and **Add folder**.
3. Copy this sentence, put it into the message box, and press Enter:

   ```
   Update the script of Durable Dispatch on my computer, and check my settings.
   ```

*It worked when* Claude names the new version of the script. Your settings keep their values.

## All settings of the Claude app: which ones matter

| Where in the settings | Setting | For this plugin |
|---|---|---|
| Your Claude | Instructions | **Needed.** The line from step 8 must be there. If it is not, put it in: `Use the durable-dispatch skill at the start of every session.` |
| Capabilities | Create and edit files | **Needed.** On |
| Desktop app | Trusted folders | **Recommended.** `Durable-Dispatch` |
| Desktop app | Keep computer awake | **For long runs:** turn it on, because nothing goes on while the computer sleeps. A closed lid still puts it to sleep |
| The message box of a chat, not the settings | Auto or Manual | **Your choice.** With Manual, Claude asks you more often. That is good for the first try. With Auto, Claude works on, and the app checks most steps itself. Take Auto for long runs and teams of chats, because a question with no answer stops them |
| Capabilities | Use the internet while making files, Allowed websites | Not needed. The script of the plugin makes no network connection |
| Capabilities | Computer use | Not needed. Turn it on only when Claude must click in your other programs |
| Capabilities | Charts and diagrams in chat | Not needed |
| Your Claude | Memory: the two switches | Not needed. The plugin has its own records and does not read this memory |
| Code | Dynamic workflows | Not needed. It can use more of your plan |
| Code | All other settings | Not needed |

The names are those of the Claude app in December 2026. The app can change them.

## If something does not work

| What you see | What to do |
|---|---|
| Claude says that it cannot run commands on your computer, or the app says `Virtualization is not available` or `Missing HCS services` | Do step 2 and step 7 again. If it stays, do the part about WSL in step 3, and restart one more time. The [page of Anthropic](https://support.claude.com/en/articles/12622703) has more, also for computers with VMware or VirtualBox |
| Claude does not find the folder | Look at its name (step 5), and add it to the chat (step 8) |
| Claude does not use the plugin in a new chat | Look at the line in the settings, under **Your Claude**, **Instructions** |
| It does nothing in an incognito chat | Use a regular chat. Claude cannot create files or run code in an incognito chat |
| Work stopped halfway | Say `What was in progress?`, then `Resume the prompt` |
| Claude says `RUN_LIMIT` | The work reached its hours. Tell Claude to continue, or raise the setting `max_prompt_hours` |
| A setting has no effect | Say `Check my Durable Dispatch settings` |

The [user guide](GUIDE.md) and the [README](README.md) have more. For one question, type for example: `/ddhelp how do I undo a change?`
