#!/usr/bin/env python3
"""Push local files to GitHub main via Git Data API through lovable connector.
usage: ghpush.py "commit message" path1 path2 ...   (paths relative to /tmp/repo; a path that no longer exists locally is deleted)"""
import sys, json, base64, subprocess, os, tempfile
C=os.environ.get("GH_CONNECTION","<your GitHub connection id>"); R="/repos/Bqsqwadtechnologies/Bq-sqwad-game-"
ROOT=os.environ.get("REPO","/tmp/repo")
def call(path, method="GET", body=None):
    cmd=["lovable","connections","call",C,R+path,"-X",method,"--json"]
    if body is not None:
        f=tempfile.NamedTemporaryFile("w",delete=False,suffix=".json"); json.dump(body,f); f.close()
        cmd+=["-d","@"+f.name]
    p=subprocess.run(cmd,capture_output=True,text=True)
    try: d=json.loads(p.stdout)
    except Exception: print(p.stdout[:2000],p.stderr[:2000]); sys.exit(1)
    if d.get("status",0)>=300: print("ERR",path,d.get("status"),str(d.get("body"))[:1500]); sys.exit(1)
    return d["body"]
msg=sys.argv[1]; paths=sys.argv[2:]
head=call("/git/ref/heads/main")["object"]["sha"]
LAST=os.path.join(ROOT,".git_last_push")
if os.path.exists(LAST):
    last=open(LAST).read().strip()
    if last and last!=head:
        cmp=call("/compare/%s...%s"%(last,head))
        theirs=[x["filename"] for x in cmp.get("files",[])]
        print("NOTE: others pushed since my last push:",theirs)
        clash=[p for p in paths if p in theirs]
        if clash:
            print("ABORT: these files changed upstream, merge first:",clash); sys.exit(2)
base_tree=call("/git/commits/"+head)["tree"]["sha"]
tree=[]
for p in paths:
    if not os.path.exists(os.path.join(ROOT,p)):   # file removed locally -> delete it on main
        tree.append({"path":p,"mode":"100644","type":"blob","sha":None}); print("delete",p); continue
    data=open(os.path.join(ROOT,p),"rb").read()
    b=call("/git/blobs","POST",{"content":base64.b64encode(data).decode(),"encoding":"base64"})
    tree.append({"path":p,"mode":"100644","type":"blob","sha":b["sha"]})
    print("blob",p,len(data))
t=call("/git/trees","POST",{"base_tree":base_tree,"tree":tree})
c=call("/git/commits","POST",{"message":msg,"tree":t["sha"],"parents":[head]})
call("/git/refs/heads/main","PATCH",{"sha":c["sha"]})
open(LAST,"w").write(c["sha"])
print("PUSHED",c["sha"][:7],"parent",head[:7])
