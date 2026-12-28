"""Written battle tunes (battle_tunes.py) orchestrated in three styles, on the GPU box in the ACE-Step
environment (see gen_music.sh): expects the WAVs in /data/audio/war, writes to its out/."""
import json,wave
from pathlib import Path
from acestep.handler import AceStepHandler
from acestep.inference import GenerationConfig,GenerationParams,generate_music
d=Path("/data/audio/war");out=d/"out";out.mkdir(exist_ok=True)
ST=dict(metal="fast aggressive symphonic metal battle theme, distorted rhythm guitars, double kick drums, virtuosic lead guitar and orchestral brass melody, dark minor key, dangerous and urgent, game boss fight music, instrumental",
 orchestra="furious fast orchestral battle music, dark minor key, racing string ostinato, blazing brass melody, thundering taiko and snare drums, choir stabs, dangerous and relentless, epic fantasy game combat soundtrack, instrumental",
 jrpg="intense fast JRPG boss battle theme, dark minor key, driving bass, soaring brass and strings melody, rock drums, electric guitar, dramatic orchestral hits, menacing and urgent, game combat soundtrack, instrumental")
dit=AceStepHandler();dit.initialize_service(project_root="/data/audio/ace-step",config_path="acestep-v15-turbo",device="cuda")
k=0
for n,bpm,key in(("storm",192,"D minor"),("hunt",176,"E minor"),("duel",168,"C minor"),("siege",200,"A minor")):
    w=wave.open(str(d/(n+".wav")));s=w.getnframes()/w.getframerate()
    for st,cap in ST.items():
        k+=1;p=dict(task_type="cover",src_audio=str(d/(n+".wav")),caption=cap,bpm=bpm,keyscale=key,timesignature="4",duration=s,audio_cover_strength=.6)
        r=generate_music(dit,None,GenerationParams(lyrics="[Instrumental]",instrumental=True,thinking=False,use_cot_metas=False,use_cot_caption=False,use_cot_language=False,**p),GenerationConfig(batch_size=1,audio_format="flac",use_random_seed=False,seeds=[5000+k]),save_dir=str(out/".tmp"))
        if not r.success:print("MUSIC FAIL",n,st,r.error,flush=True);continue
        Path(r.audios[0]["path"]).replace(out/f"{n}_{st}.flac");(out/f"{n}_{st}.json").write_text(json.dumps({**p,"seed":5000+k}));print("MUSIC",n,st,flush=True)
