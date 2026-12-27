// quickclock: a clock for a test of several programs that hurries while they all sleep. LD_PRELOAD=quickclock.so QUICK=8
// All programs of one run share one clock (in shared memory). While every one of them sleeps, waiting for its next frame, it runs
// QUICK times as fast. While one is at work, it runs QUICK_BUSY times as fast for the first QUICK_GRACE ms of that work and at real
// pace after that: loading for five seconds is a standstill of five seconds in there as well.
// A sleeping game whose other threads are busy is at work too.
// The program that begins the run (the one carrying the packets) is not counted as at work, but with QUICK_ALONE=1 it is.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/select.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

typedef long long ns;
#define SEC 1000000000LL
#define MANY 16
struct shared {
	atomic_int lock;
	ns at, shown, first, wall, asked;		// real time of the last look, and what the clock showed then
	double fast, busy;
	ns grace;
	struct { int pid; ns since; ns worked; } who[MANY];	// since: at work since then, 0 while asleep
};
static struct shared *s, own;
static int mine = -1, begun_here;
static char name[64];

static int (*vdso)(clockid_t, struct timespec *);
static ns real(void) {
	struct timespec t;
	if (vdso) vdso(CLOCK_MONOTONIC, &t); else syscall(SYS_clock_gettime, CLOCK_MONOTONIC, &t);
	return t.tv_sec * SEC + t.tv_nsec;
}
static ns wall(void) { struct timespec t; if (vdso) vdso(CLOCK_REALTIME, &t); else syscall(SYS_clock_gettime, CLOCK_REALTIME, &t); return t.tv_sec * SEC + t.tv_nsec; }
static struct timespec ts(ns v) { return (struct timespec){v / SEC, v % SEC}; }
static ns min(ns a, ns b) { return a < b ? a : b; }
static ns max(ns a, ns b) { return a > b ? a : b; }

static void lock(void) {
	int n = 0;
	while (atomic_exchange_explicit(&s->lock, 1, memory_order_acquire)) if (++n > 2000000) break; // its holder was killed
}
static void unlock(void) { atomic_store_explicit(&s->lock, 0, memory_order_release); }
// Gone, or ended and not yet asked after by its parent.
static int dead(int pid) {
	char path[40], text[300]; snprintf(path, sizeof path, "/proc/%d/stat", pid);
	int f = open(path, O_RDONLY); if (f < 0) return 1;
	ssize_t n = read(f, text, sizeof text - 1); close(f);
	if (n <= 0) return 1;
	text[n] = 0; char *e = strrchr(text, ')');
	return e && e[1] && e[2] == 'Z';
}
// With the lock held: brings the clock up to `now`.
static void look(ns now) {
	if (now <= s->at) return;
	ns from = 0;
	for (int i = 0; i < MANY; i++) if (s->who[i].since) {
		if (now - s->who[i].since > SEC / 2 && now - s->asked > SEC / 5) { s->asked = now; if (dead(s->who[i].pid)) { s->who[i].since = 0; continue; } }
		from = from ? min(from, s->who[i].since) : s->who[i].since;
	}
	ns a = from ? max(s->at, min(now, from)) : now;				// asleep until here
	ns b = from ? max(a, min(now, from + s->grace)) : now;		// short work until here
	s->shown += (ns)((a - s->at) * s->fast + (b - a) * s->busy) + (now - b);
	s->at = now;
}
static ns shown(void) {
	if (!s) return real();
	lock(); look(real()); ns v = s->shown; unlock();
	return v;
}
static int counted(void) { return mine >= 0 && syscall(SYS_gettid) == getpid(); }
static void work(int on) {
	if (!s || !counted()) return;
	lock(); ns now = real(); look(now);
	if (!on && s->who[mine].since) s->who[mine].worked += now - s->who[mine].since;
	s->who[mine].since = on ? (s->who[mine].since ? s->who[mine].since : now) : 0; unlock();
}

__attribute__((constructor)) static void begin(void) {
	vdso = dlsym(RTLD_NEXT, "clock_gettime");
	const char *k = getenv("QUICK"), *at = getenv("QUICK_AT"), *b = getenv("QUICK_BUSY"), *g = getenv("QUICK_GRACE");
	if (!k || atof(k) <= 1) return;
	// Shells, `timeout` and what the game asks of the system are not in the run, only the game itself.
	char exe[512] = ""; ssize_t n = readlink("/proc/self/exe", exe, sizeof exe - 1);
	if (n < 0 || !(strstr(exe, "odot") || getenv("QUICK_ANY"))) return;
	if (!at) {
		snprintf(name, sizeof name, "/quickclock_%d", getpid());
		shm_unlink(name);
	} else snprintf(name, sizeof name, "%s", at);
	int f = shm_open(name, O_RDWR | O_CREAT, 0600);
	if (f < 0 || ftruncate(f, sizeof own)) return;
	void *p = mmap(NULL, sizeof own, PROT_READ | PROT_WRITE, MAP_SHARED, f, 0);
	close(f);
	if (p == MAP_FAILED) return;
	s = p;
	if (!at) {
		begun_here = 1;
		s->at = s->shown = s->first = real(); s->wall = wall() - s->first; s->fast = atof(k); s->busy = b ? atof(b) : 1; s->grace = g ? (ns)(atof(g) * 1e6) : 0;
		setenv("QUICK_AT", name, 1);
	}
	if (at || getenv("QUICK_ALONE")) {
		lock();
		for (int i = 0; i < MANY && mine < 0; i++) if (!s->who[i].pid) { s->who[i].pid = getpid(); mine = i; }
		unlock();
		work(1);
	}
}
__attribute__((destructor)) static void end(void) {
	if (s && mine >= 0) { work(0); }
	if (s && begun_here) {
		fprintf(stderr, "quickclock: %.1f s in there, %.1f s by the clock on the wall", (shown() - s->first) / 1e9, (real() - s->first) / 1e9);
		for (int i = 0; i < MANY && s->who[i].pid; i++) fprintf(stderr, ", %.1f s at work", s->who[i].worked / 1e9);
		fprintf(stderr, "\n");
		shm_unlink(name);
	}
}

int clock_gettime(clockid_t c, struct timespec *t) {
	if (s && (c == CLOCK_MONOTONIC || c == CLOCK_MONOTONIC_RAW || c == CLOCK_MONOTONIC_COARSE || c == CLOCK_BOOTTIME)) { *t = ts(shown()); return 0; }
	if (s && (c == CLOCK_REALTIME || c == CLOCK_REALTIME_COARSE)) { *t = ts(s->wall + shown()); return 0; }
	return vdso ? vdso(c, t) : syscall(SYS_clock_gettime, c, t);
}
int gettimeofday(struct timeval *t, void *z) {
	(void)z; struct timespec n; clock_gettime(CLOCK_REALTIME, &n); t->tv_sec = n.tv_sec; t->tv_usec = n.tv_nsec / 1000; return 0;
}
time_t time(time_t *t) { struct timespec n; clock_gettime(CLOCK_REALTIME, &n); if (t) *t = n.tv_sec; return n.tv_sec; }
// Threads that wait for each other until a time of day: as long as was asked, by the real clock.
int pthread_cond_timedwait(pthread_cond_t *c, pthread_mutex_t *m, const struct timespec *until) {
	static int (*was)(pthread_cond_t *, pthread_mutex_t *, const struct timespec *);
	if (!was) was = dlvsym(RTLD_NEXT, "pthread_cond_timedwait", "GLIBC_2.3.2");
	if (!s) return was(c, m, until);
	struct timespec u = ts(until->tv_sec * SEC + until->tv_nsec - (s->wall + shown()) + wall());
	return was(c, m, &u);
}
static ns spent(void) { struct timespec t; syscall(SYS_clock_gettime, CLOCK_PROCESS_CPUTIME_ID, &t); return t.tv_sec * SEC + t.tv_nsec; }
// Sleeps until the shared clock has moved on by `want`. A game whose other threads are busy meanwhile (they build the walking map, or read
// a level) is at work as well, or what they make would come later than it does in a game.
static void rest(ns want) {
	static int others;		// they were busy when last looked at
	ns until = shown() + want, left;
	int me = counted();
	if (!me || !others) work(0);
	while ((left = until - shown()) > 0) {
		ns w = max(1000, (ns)(left / (me && others ? 1 : s->fast)));
		if (me) w = min(w, SEC / 2000);
		struct timespec t = ts(w);
		ns r = real(), c = me ? spent() : 0;
		syscall(SYS_nanosleep, &t, NULL);
		if (me && (spent() - c) * 4 > real() - r) { if (!others) { others = 1; work(1); } }
		else if (me && others) { others = 0; work(0); }
	}
	work(1);
}
int nanosleep(const struct timespec *want, struct timespec *left) {
	if (!s) return syscall(SYS_nanosleep, want, left);
	if (left) *left = (struct timespec){0, 0};
	rest(want->tv_sec * SEC + want->tv_nsec);
	return 0;
}
int usleep(useconds_t us) { struct timespec w = ts(us * 1000LL); return nanosleep(&w, NULL); }
