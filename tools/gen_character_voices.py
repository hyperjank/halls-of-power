#!/usr/bin/env python3
"""HALLS OF POWER character voices: Breeze native/designed voices (NO personal clone / NO Zizek voice).
Distinct pitch+FX per character -> 22.05k mono WAV + manifest. Run with --only id1,id2 to subset."""
import json, os, subprocess, sys, time, urllib.request, urllib.error
from pathlib import Path
OUT = Path("/home/beast/projects/halls-of-power/assets/audio/voice")
RAW = Path("/home/beast/.hermes/cache/scratch/hop_voice_native_raw")
API = "https://api.breeze.blue"
UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36"
# Breeze native/designed library voices (verified via GET /v1/voices) - never the user's personal clone.
V = {"asher": "voc_bd9xj6jwrsr5", "reeve": "voc_67r4jvh5asgg", "deema": "voc_9k38qhkc6qrm",
     "alma": "voc_6t4xfzxkq25c", "neo": "voc_phyzjevb82fy", "jamie": "voc_ux82wqhag4rt"}
FX = {
 "principal": "highpass=f=320,lowpass=f=3300,equalizer=f=1100:t=q:w=1.6:g=7,acrusher=level_in=1:level_out=1:bits=9:mode=lin:mix=0.22,acompressor=threshold=-18dB:ratio=4:attack=5:release=120,aecho=0.85:0.6:55:0.18",
 "milo": "highpass=f=150,equalizer=f=2700:t=q:w=1.4:g=4,acrusher=bits=10:mix=0.14",
 "priscilla": "highpass=f=200,equalizer=f=3200:t=q:w=1.5:g=5,equalizer=f=250:t=q:w=1.2:g=-2",
 "dex": "lowpass=f=6800,equalizer=f=180:t=q:w=1.2:g=4,acrusher=bits=12:mix=0.08",
 "tank": "lowpass=f=4800,equalizer=f=140:t=q:w=1.2:g=5,acompressor=threshold=-20dB:ratio=3",
 "sunny": "lowpass=f=6200,aecho=0.8:0.7:90:0.24,equalizer=f=2200:t=q:w=2:g=2",
 "wren": "highpass=f=380,lowpass=f=3600,acrusher=level_in=1:level_out=1:bits=8:mode=log:mix=0.18,equalizer=f=1500:t=q:w=1.4:g=5,aecho=0.9:0.5:30:0.10",
 "marge": "highpass=f=260,equalizer=f=2800:t=q:w=1.4:g=5,acrusher=bits=11:mix=0.10",
 "hilda": "highpass=f=220,equalizer=f=1500:t=q:w=1.3:g=5,acrusher=bits=10:mix=0.12,acompressor=threshold=-20dB:ratio=3",
 "bookworm": "highpass=f=300,lowpass=f=3800,equalizer=f=800:t=q:w=1.4:g=5,aecho=0.9:0.6:70:0.2,acrusher=bits=9:mix=0.12",
 "admin": "highpass=f=260,lowpass=f=4200,equalizer=f=1900:t=q:w=1.2:g=6,acrusher=bits=8:mode=log:mix=0.25",
 "boss": "highpass=f=120,equalizer=f=1800:t=q:w=1.2:g=3,asoftclip=type=tanh:threshold=0.6:output=1.1,acompressor=threshold=-20dB:ratio=3",
 "watch": "highpass=f=280,equalizer=f=2400:t=q:w=1.4:g=5,acrusher=bits=10:mix=0.12",
 "baron": "lowpass=f=6000,equalizer=f=160:t=q:w=1.2:g=5,asoftclip=type=tanh:threshold=0.5:output=1.15",
 "arcade": "highpass=f=300,equalizer=f=3000:t=q:w=1.4:g=6,acrusher=bits=9:mix=0.2",
 "hoa": "highpass=f=240,equalizer=f=2600:t=q:w=1.5:g=5,equalizer=f=260:t=q:w=1.2:g=-2",
}
# id, speaker, voice, pitch, tempo, fx, text
CLIPS = [
 ("principal_1","Principal Powers","asher",0.9,0.96,"principal","A new student joined us today. Please do not learn their name."),
 ("principal_2","Principal Powers","asher",0.9,1.0,"principal","Whoever has the bells, please give back the bells. This is not a drill. It is a noise."),
 ("principal_3","Principal Powers","asher",0.9,0.96,"principal","Let's discuss your permanent record. I have it right here. It is getting heavier."),
 ("milo_wave","Milo","deema",1.22,1.22,"milo","The crowd goes wild! There are nine people here! The crowd of NINE goes wild!"),
 ("priscilla_wave","Priscilla","alma",1.09,1.06,"priscilla","I would like to remind everyone, this is a coup. I filed the paperwork."),
 ("dex_wave","Dex","reeve",0.86,0.95,"dex","Page forty-one. Cut in front of me at the water fountain. Twice."),
 ("tank_wave","Tank","neo",0.7,0.85,"tank","Hi! Sorry in advance."),
 ("sunny_wave","Sunny","deema",0.98,0.9,"sunny","There. Now he has a past."),
 ("wren_wave","Wren","alma",1.05,1.02,"wren","I am taping over the school play, but I am getting this."),
 ("marge_wave","Marge","deema",1.14,1.05,"marge","Walk. Do not run. ...Oh. Running. During hall duty. Ticket."),
 ("milo_1","Milo","deema",1.2,1.2,"milo","Coach Brenda's running drills in the gym! She's yelling things that sound like basketball poetry!"),
 ("priscilla_1","Priscilla","alma",1.08,1.05,"priscilla","If we take the gym, we'll need a permit. I prepared one and signed it anonymous."),
 ("bookworm_1","The Bookworm","reeve",0.92,0.9,"bookworm","Shhh. This is a library."),
 ("hilda_1","Lunch Lady Hilda","alma",0.88,0.98,"hilda","I have a ladle and a hairnet and nothing left to lose. Jump the wave, sweetie."),
 ("admin_admin_1","Admin Admin","asher",1.0,1.0,"admin","Your appointment has been rescheduled. Your settings have been updated. Please take a number."),
 ("wren_1","Wren","alma",1.06,1.02,"wren","I've got the AV cart. If we can find the school bell controls, I can ruin everyone's schedule."),
 ("sunny_1","Sunny","deema",0.98,0.92,"sunny","I'm going to paint a mustache on everyone in administration. For the mural."),
 ("tank_1","Tank","neo",0.72,0.86,"tank","I'll flatten the line. Then I'll apologize. Then I'll tuck them in."),
 ("boss_principal_powers","Principal Powers","asher",0.9,0.95,"principal","I have read your permanent record. All of it. I have notes."),
 ("boss_the_bookworm","The Bookworm","reeve",0.9,0.88,"bookworm","Heavy attacks get shushed in my stacks. Light, dance, and leave the whispering to me."),
 ("boss_lunch_lady_hilda","Lunch Lady Hilda","alma",0.86,0.96,"hilda","I have a ladle and a hairnet and nothing left to lose. Jump the wave, sweetie."),
 ("boss_admin_admin","Admin Admin","asher",1.0,1.0,"admin","You are now entering the queue. Please do not attack the shield. Please do attack the shield. I have updated your settings."),
 ("boss_officer_marge","Officer Marge","deema",1.1,1.04,"marge","Walk. Don't run. ...Oh, you ran. Ticket."),
 ("boss_captain_chad","Captain Chad","asher",0.84,0.94,"boss","Nobody out-carries me on my own court. Nobody out-respects me either, but that is separate."),
 ("boss_coach_brenda","Coach Brenda","deema",0.92,1.05,"boss","Drop and give me twenty! Now wheeze an apology!"),
 ("boss_deputy_kevin","Deputy Kevin","reeve",0.88,0.98,"boss","I have been furious for four minutes. I am not done."),
 ("boss_paint_pete","Paint Pete","jamie",0.94,0.92,"boss","I'm painting you out of the mural. Stay still."),
 ("boss_doctor_detention","Doctor Detention","alma",0.94,0.96,"admin","Your diagnosis is detention. Two weeks. Do not thank me."),
 ("boss_dean_discipline","Dean Discipline","asher",0.78,0.9,"boss","I have a binder of consequences, and you are in the appendix."),
 ("boss_vice_principal_vex","Vice Principal Vex","alma",0.95,0.98,"boss","I have read the handbook. The handbook says I am right."),
 ("boss_watch_captain","Neighborhood Watch Captain","deema",0.96,1.02,"watch","Curfew is nine o'clock. It is currently three-fifteen. I am writing you up for existing."),
 ("boss_food_truck_baron","Food Truck Baron","asher",0.8,0.88,"baron","You want the secret menu? Nobody gets the secret menu. I raised the prices while you were reading this."),
 ("boss_arcade_champ","Arcade Champ","reeve",1.06,1.12,"arcade","Button mashing? Against me? I have four hundred thousand tickets and absolutely nothing else."),
 ("boss_hoa_president","HOA President","alma",0.92,0.96,"hoa","Your lawn is uneven. Your coup is uneven. I am issuing a citation for both, effective immediately."),
]

def api_key():
    for line in (Path.home()/".hermes"/".env").read_text().splitlines():
        if line.startswith("BREEZE_API_KEY="):
            return line.split("=",1)[1].strip().strip('"').strip("'")
    raise SystemExit("no key")

def synth(voice_id, text, instr, key, dest):
    body=json.dumps({"text":text,"instructions":instr}).encode()
    req=urllib.request.Request(f"{API}/v1/text-to-speech/{voice_id}?output_format=mp3_44100_128", data=body, method="POST", headers={"xi-api-key":key,"Content-Type":"application/json","User-Agent":UA})
    with urllib.request.urlopen(req, timeout=300) as r:
        dest.write_bytes(r.read())

def fx(clip, src, dest):
    _id, spk, vv, p, t, fxn, text = clip
    atempo=max(0.5,min(2.0,t/p))
    chain=(f"asetrate=44100*{p:.4f},aresample=44100,atempo={atempo:.4f},{FX[fxn]},loudnorm=I=-16:TP=-1.5:LRA=7,aresample=22050")
    subprocess.run(["ffmpeg","-v","error","-y","-i",str(src),"-af",chain,"-ac","1","-ar","22050","-c:a","pcm_s16le",str(dest)], check=True)

def main():
    only = None
    if "--only" in sys.argv:
        only = set(sys.argv[sys.argv.index("--only")+1].split(","))
    RAW.mkdir(parents=True, exist_ok=True); OUT.mkdir(parents=True, exist_ok=True)
    key=api_key(); manifest_path=OUT/"manifest.json"
    manifest=json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    instr_map={"PRINCIPAL":"Speak like a bored school principal over a scratchy PA: flat, clipped, monotone, slightly nasal.","MILO":"Shout with manic gleeful energy, over-caffeinated stadium announcer, fast and shouty.","PRISCILLA":"Speak primly and precisely, crisp and clipped, smug formal notice.","DEX":"Low, quiet, flat deadpan, reading a grudge list.","TANK":"Slow, very low, gentle apologetic.","SUNNY":"Soft, airy, dreamy sing-song, slow and satisfied.","WREN":"Hushed, focused, matter-of-fact camcorder narration.","MARGE":"Sharply officious, clipped, smug pause.","BOOKWORM":"Whispering, pedantic librarian hush.","HILDA":"Loud, warm, threatening lunch lady drawl.","ADMIN":"Robotic, bureaucratic, dead-eyed helpdesk tone.","WATCH":"Officious neighborhood patrol clippiness.","BARON":"Smooth, greedy food truck showman.","ARCADE":"Nasty nasal teen arcade braggart.","HOA":"Tight, clipped, self-important HOA notice.","BOSS":"Loud theatrical boss monologue."}
    for clip in CLIPS:
        cid, spk, vv, p, t, fxn, text = clip
        if only and cid not in only:
            continue
        raw = RAW/f"{cid}.mp3"; dest = OUT/f"{cid}.wav"
        try:
            if not (raw.exists() and raw.stat().st_size > 2000):
                instr = instr_map.get(fxn.upper(), "Cartoonish, energetic middle-school character voice.") + " Keep it funny and slightly goofy."
                for attempt in range(3):
                    try:
                        synth(V[vv], text, instr, key, raw); break
                    except urllib.error.HTTPError as e:
                        if e.code == 429:
                            time.sleep(8 + attempt*6); continue
                        raise
            fx(clip, raw, dest)
            manifest[cid]={"file":f"{cid}.wav","speaker":spk,"text":text,"voice":vv,"native":True}
            print("OK", cid, dest.stat().st_size, flush=True)
        except Exception as e:
            print("FAIL", cid, type(e).__name__, str(e)[:120], flush=True)
    manifest_path.write_text(json.dumps(manifest, indent=2))
    return 0

if __name__ == "__main__":
    sys.exit(main())
