"""Written battle tunes of the lands (battle_tunes.py, the versions without drums: the user finds drums
annoying over time, and wanted flutes in the North and the deserts) orchestrated by ACE-Step on the GPU box,
in its environment. Expects the WAVs in /data/audio/lands, writes to its out/."""
import json,wave
from pathlib import Path
from acestep.handler import AceStepHandler
from acestep.inference import GenerationConfig,GenerationParams,generate_music
d=Path("/data/audio/lands");out=d/"out";out.mkdir(exist_ok=True)
FL="virtuosic solo flute melody"
L=dict(
 north=(172,"D minor","nordic","wooden flute, nyckelharpa, hardanger fiddle, lyre","cold and fierce",2),
 desert=(172,"D minor","arabian desert","ney flute, oud, qanun, middle eastern strings, phrygian dominant scale","hot and dangerous",2),
 ancient=(160,"A minor","ancient egyptian","ney flute, harp, low cellos, hungarian minor scale","ominous and mysterious",2),
 grassland=(184,"G minor","medieval folk","racing solo fiddle, hurdy-gurdy, lute, cellos","bold and adventurous",1),
 mediterranean=(186,"A minor","spanish","rapid virtuosic flamenco guitar, mandolin, fiery strings, andalusian cadence","passionate and dangerous",1))
ST=dict(folk="fast intense {0} battle music, acoustic, {3}{1}, {2}, hammering plucked and bowed ostinato, minor key, urgent, no percussion, no drums, game combat soundtrack, instrumental",
 strings="furious fast {0} chamber strings battle music, {3}{1}, racing staccato cello and violin ostinato, {2}, minor key, relentless, no percussion, no drums, game combat soundtrack, instrumental")
dit=AceStepHandler();dit.initialize_service(project_root="/data/audio/ace-step",config_path="acestep-v15-turbo",device="cuda")
k=0
for n,(bpm,key,land,ins,mood,tries) in L.items():
    w=wave.open(str(d/(n+".wav")));s=w.getnframes()/w.getframerate()
    for st,cap in [(f"{x}_{i}",c) for x,c in ST.items() for i in range(1,tries+1)]:
        k+=1;p=dict(task_type="cover",src_audio=str(d/(n+".wav")),caption=cap.format(land,ins,mood,FL+", " if tries>1 else ""),bpm=bpm,keyscale=key,timesignature="4",duration=s,audio_cover_strength=.6)
        r=generate_music(dit,None,GenerationParams(lyrics="[Instrumental]",instrumental=True,thinking=False,use_cot_metas=False,use_cot_caption=False,use_cot_language=False,**p),GenerationConfig(batch_size=1,audio_format="flac",use_random_seed=False,seeds=[6100+k]),save_dir=str(out/".tmp"))
        if not r.success:print("MUSIC FAIL",n,st,r.error,flush=True);continue
        Path(r.audios[0]["path"]).replace(out/f"{n}_{st}.flac");(out/f"{n}_{st}.json").write_text(json.dumps({**p,"seed":6100+k}));print("MUSIC",n,st,flush=True)
