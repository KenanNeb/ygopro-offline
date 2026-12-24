import sqlite3,subprocess,sys,os
root=sys.argv[1]; want=(511000604,511777000,89631139,46986414)
os.makedirs(root+"/pics",exist_ok=True)
if os.path.exists("/tmp/few.cdb"): os.remove("/tmp/few.cdb")
out=sqlite3.connect("/tmp/few.cdb")
first=True
for db in ("cards.cdb","expansions/anime.cdb"):
    src=sqlite3.connect(root+"/"+db)
    for table in ("datas","texts"):
        cols=[r[1] for r in src.execute(f"pragma table_info({table})")]
        if first: out.execute(f"create table {table} ({','.join(cols)}, primary key(id))")
        rows=src.execute(f"select * from {table} where id in {want}").fetchall()
        out.executemany(f"insert or ignore into {table} values ({','.join('?'*len(cols))})",rows)
    first=False
out.commit(); out.close()
print(subprocess.run([sys.executable,"tools/card_images/make_card_images.py","/tmp/few.cdb",root+"/pics"],capture_output=True,text=True))
print(os.listdir(root+"/pics"))
