import json,sys,collections
rows=[json.loads(l) for f in sys.argv[1:] for l in open(f)]
g=collections.OrderedDict()
for r in rows: g.setdefault((r['name'],r['skill']),[]).append(r)
print("%-14s %-10s %3s %5s %5s %5s %5s %5s %5s %4s %5s %5s %5s | lost in wave | dry in wave | at once 0/1/2/3+ %% | boxes" % ("set","bot","n","win%","lost","left","shots","miss","miss%","inj","secs","dry%","most"))
for (n,s),a in g.items():
    N=len(a); m=lambda f: sum(map(f,a))/N
    w=[r for r in a if r['win']]
    lostin=collections.Counter(r['wave']+1 if r['by']!='time out' else 'time' for r in a if not r['win'])
    dry=collections.Counter(d for r in a for d in set(r['dry']))
    o=[sum(r['at_once'][i] for r in a) for i in range(5)]; t=sum(o)
    bx=collections.Counter(b[0] for r in a for b in r['boxes'])
    print("%-14s %-10s %3d %5.0f %5.0f %5.0f %5.0f %5.0f %5.0f %4.1f %5.0f %5.0f %5.1f | %s | %s | %s | %s" % (n,s,N,100*len(w)/N,m(lambda r:r['taken']),
      sum(r['left'] for r in w)/max(len(w),1),m(lambda r:r['shots']),m(lambda r:r['shots']-r['hits']),100*(1-sum(r['hits'] for r in a)/max(1,sum(r['shots'] for r in a))),
      m(lambda r:r['injectors']),m(lambda r:r['time']),100*m(lambda r:bool(r['dry'])),m(lambda r:r['most']),dict(sorted(lostin.items(),key=str)),dict(sorted(dry.items())),
      '/'.join('%.0f'%(100*x/t) for x in (o[0],o[1],o[2],o[3]+o[4])),{k:round(v/N,2) for k,v in bx.items()}))
