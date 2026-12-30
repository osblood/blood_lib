# happ

Runs a happ: a folder with `happ.otoml`, `views/*.hview` and `widgets/*.hview`. The Navigator opens happs with it.

| Package | Is | Has a window |
|---|---|---|
| `happ` | reads the files, holds the states, asks services, and makes the tree that is drawn | no |
| `happ_draw` | draws that tree with the native controls, and takes what a person does | yes |

A server that runs happs takes `happ` alone. `happ_draw` lies in `lib_window/`, because it needs the packages of poraui (`hero`, `hero.core`, `hero.theme`, `hero.scene`): name them in `workspace.blood` too, and `make libs` brings them all to `lib/`.

```blood
let folder = happ.open_folder(dir)?               // or happ.open_texts([...]), out of a program
let app = happ_draw.App.new(move folder, "main", now, dark)
// draw:  happ_draw.draw(app, mut v)              on a message:  app.on(move msg, mut cmds)
// every turn: app.tick(now), then carry out what is in app.rt.want, and give the answers to app.reply(id, body)
```

Whole programs: `blood_navigator/app/happ_window.blood`.
