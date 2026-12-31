/* The files of /proc as Linux writes them, made from what macOS tells: see mac_proc.blood. Of processes of another account
 * macOS tells the name, the parent, the owner and the start, but no processor time, memory, files or arguments: those are 0
 * or not there. Every function gives the length of the whole answer, also when `cap` is less, or -errno. */
#include <stddef.h>
#include <stdint.h>
#include <errno.h>

#ifndef __APPLE__
int64_t hero_mac_proc_read(const uint8_t *p, size_t n, uint8_t *out, size_t cap) { (void)p; (void)n; (void)out; (void)cap; return -ENOSYS; }
int64_t hero_mac_proc_list(const uint8_t *p, size_t n, uint8_t *out, size_t cap) { (void)p; (void)n; (void)out; (void)cap; return -ENOSYS; }
int64_t hero_mac_proc_link(const uint8_t *p, size_t n, uint8_t *out, size_t cap) { (void)p; (void)n; (void)out; (void)cap; return -ENOSYS; }
#else
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <libproc.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <net/if.h>
#include <net/if_dl.h>
#include <net/if_types.h>
#include <net/route.h>
#include <netinet/in.h>
#include <grp.h>
#include <pthread.h>
#include <pwd.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/proc_info.h>
#include <sys/socket.h>
#include <sys/sysctl.h>
#include <sys/time.h>
#include <unistd.h>

typedef struct { uint8_t *at; size_t cap, len; } Out;

static void put(Out *o, const void *d, size_t n) {
    if (o->len < o->cap) memcpy(o->at + o->len, d, n < o->cap - o->len ? n : o->cap - o->len);
    o->len += n;
}
__attribute__((format(printf, 2, 3))) static void say(Out *o, const char *f, ...) {
    char line[2048];
    va_list a;
    va_start(a, f);
    int n = vsnprintf(line, sizeof line, f, a);
    va_end(a);
    if (n > 0) put(o, line, (size_t)n < sizeof line ? (size_t)n : sizeof line - 1);
}
/* A path in a table: blanks as numbers. */
static void say_path(Out *o, const char *p) {
    for (; *p; p++) {
        if (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\\') say(o, "\\%03o", (unsigned char)*p);
        else put(o, p, 1);
    }
}

static uint64_t number(const char *name) {
    uint64_t v = 0;
    size_t n = sizeof v;
    return sysctlbyname(name, &v, &n, NULL, 0) == 0 ? (n == 4 ? (uint32_t)v : v) : 0;
}
static void words(const char *name, char *out, size_t cap) {
    size_t n = cap - 1;
    memset(out, 0, cap);
    if (sysctlbyname(name, out, &n, NULL, 0) != 0) out[0] = 0;
}

/* The second of the boot. macOS moves it when its clock is set, while the start of a process stays what it was. So one program
 * asks it once: then `btime` and the ticks of a start always give the same second together. */
static int64_t boot;
static pthread_once_t boot_once = PTHREAD_ONCE_INIT;
static mach_timebase_info_data_t base;
static void ask_boot(void) {
    struct timeval t = {0};
    size_t n = sizeof t;
    sysctlbyname("kern.boottime", &t, &n, NULL, 0);
    boot = t.tv_sec;
    mach_timebase_info(&base);
}
static int64_t boot_second(void) { pthread_once(&boot_once, ask_boot); return boot; }
/* Hundredths of a second, of what a processor counts. */
static uint64_t ticks_of(uint64_t t) { boot_second(); return (uint64_t)((__uint128_t)t * base.numer / base.denom / 10000000); }

static int process(int pid, struct kinfo_proc *k) {
    int name[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PID, pid};
    size_t n = sizeof *k;
    if (sysctl(name, 4, k, &n, NULL, 0) != 0) return -errno;
    return n < sizeof *k || k->kp_proc.p_pid != pid ? -ENOENT : 0;
}
/* The whole name: the kernel keeps 16 letters, libproc 32. */
static void name_of(int pid, const struct kinfo_proc *k, char *out, size_t cap) {
    if (proc_name(pid, out, (uint32_t)cap) <= 0) snprintf(out, cap, "%s", k->kp_proc.p_comm);
}
static char state_of(const struct kinfo_proc *k, const struct proc_taskinfo *t) {
    if (k->kp_proc.p_stat == SZOMB) return 'Z';
    if (k->kp_proc.p_stat == SSTOP) return 'T';
    return t->pti_numrunning > 0 ? 'R' : 'S';
}

static int stat_line(Out *o, int pid) {
    struct kinfo_proc k;
    struct proc_taskinfo t = {0};
    char name[64];
    int bad = process(pid, &k);
    if (bad) return bad;
    if (proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &t, sizeof t) < (int)sizeof t) memset(&t, 0, sizeof t);
    name_of(pid, &k, name, sizeof name);
    int64_t began = (int64_t)(k.kp_proc.p_starttime.tv_sec - boot_second()) * 100 + k.kp_proc.p_starttime.tv_usec / 10000;
    say(o, "%d (%s) %c %d %d %d 0 %d 0 %d 0 %d 0 %llu %llu 0 0 %d %d %d 0 %lld %llu %llu\n", pid, name, state_of(&k, &t), k.kp_eproc.e_ppid, k.kp_eproc.e_pgid,
        getsid(pid) > 0 ? getsid(pid) : 0, k.kp_eproc.e_tpgid, t.pti_faults, t.pti_pageins, ticks_of(t.pti_total_user), ticks_of(t.pti_total_system), t.pti_priority,
        k.kp_proc.p_nice, t.pti_threadnum, began > 0 ? began : 0, t.pti_virtual_size, t.pti_resident_size / 4096);
    return 0;
}

static int status_text(Out *o, int pid) {
    struct kinfo_proc k;
    struct proc_taskinfo t = {0};
    struct rusage_info_v2 r;
    char name[64];
    int bad = process(pid, &k);
    if (bad) return bad;
    if (proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &t, sizeof t) < (int)sizeof t) memset(&t, 0, sizeof t);
    name_of(pid, &k, name, sizeof name);
    char s = state_of(&k, &t);
    const struct _pcred *c = &k.kp_eproc.e_pcred;
    const struct _ucred *u = &k.kp_eproc.e_ucred;
    say(o, "Name:\t%s\nState:\t%c (%s)\nTgid:\t%d\nPid:\t%d\nPPid:\t%d\n", name, s, s == 'Z' ? "zombie" : s == 'T' ? "stopped" : s == 'R' ? "running" : "sleeping", pid, pid, k.kp_eproc.e_ppid);
    say(o, "Uid:\t%u\t%u\t%u\t%u\nGid:\t%u\t%u\t%u\t%u\n", c->p_ruid, u->cr_uid, c->p_svuid, u->cr_uid, c->p_rgid, u->cr_groups[0], c->p_svgid, u->cr_groups[0]);
    if (t.pti_virtual_size) {
        uint64_t most = t.pti_resident_size;
        if (pid == getpid()) {
            struct rusage own;
            if (getrusage(RUSAGE_SELF, &own) == 0 && (uint64_t)own.ru_maxrss > most) most = (uint64_t)own.ru_maxrss;
        }
        uint64_t own = proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&r) == 0 ? r.ri_phys_footprint : t.pti_resident_size;
        say(o, "VmSize:\t%llu kB\nVmHWM:\t%llu kB\nVmRSS:\t%llu kB\nRssAnon:\t%llu kB\nThreads:\t%d\n", t.pti_virtual_size / 1024, most / 1024, t.pti_resident_size / 1024, own / 1024, t.pti_threadnum);
    }
    return 0;
}

/* The arguments, or with `env` the environment: words that each end with a 0. */
static int arguments(Out *o, int pid, int env) {
    struct kinfo_proc k;
    int bad = process(pid, &k);
    if (bad) return bad;
    int most = (int)number("kern.argmax"), name[3] = {CTL_KERN, KERN_PROCARGS2, pid};
    size_t n = most > 0 ? (size_t)most : 1048576;
    char *all = malloc(n + 1);
    if (!all) return -ENOMEM;
    /* Of another account it is refused: there it is empty on Linux as well, or may not be read. */
    if (sysctl(name, 3, all, &n, NULL, 0) != 0 || n < sizeof(int)) { free(all); return env ? -EACCES : 0; }
    int count;
    memcpy(&count, all, sizeof count);
    char *p = all + sizeof count, *end = all + n;
    *end = 0;
    p += strnlen(p, (size_t)(end - p));
    while (p < end && !*p) p++;
    for (int i = 0; i < count && p < end; i++) {
        size_t l = strnlen(p, (size_t)(end - p));
        if (!env) { put(o, p, l); put(o, "", 1); }
        p += l + 1;
    }
    while (env && p < end && *p) {
        size_t l = strnlen(p, (size_t)(end - p));
        put(o, p, l);
        put(o, "", 1);
        p += l + 1;
    }
    free(all);
    return 0;
}

static int *pids(int *count) {
    int room = proc_listallpids(NULL, 0) + 64, *all = malloc((size_t)room * sizeof(int));
    *count = all ? proc_listallpids(all, room * (int)sizeof(int)) : 0;
    if (*count < 0) *count = 0;
    return all;
}
static struct proc_fdinfo *files(int pid, int *count) {
    *count = 0;
    int n = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, NULL, 0);
    if (n <= 0) return NULL;
    n += 32 * (int)sizeof(struct proc_fdinfo);
    struct proc_fdinfo *all = malloc((size_t)n);
    if (!all) return NULL;
    n = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, all, n);
    *count = n > 0 ? n / (int)sizeof *all : 0;
    return all;
}

/* The words of an address as Linux shows them: each 32 bits, as they lie in memory, as one number. */
static void address(Out *o, const struct in_sockinfo *i, int family, int far) {
    int port = ntohs((uint16_t)(far ? i->insi_fport : i->insi_lport));
    uint32_t w[4] = {0};
    int old = i->insi_vflag == INI_IPV4;
    if (family == AF_INET || old) {
        struct in_addr a = far ? i->insi_faddr.ina_46.i46a_addr4 : i->insi_laddr.ina_46.i46a_addr4;
        if (family == AF_INET) { say(o, "%08X:%04X", a.s_addr, port); return; }
        w[2] = htonl(0xffff);
        w[3] = a.s_addr;
    } else memcpy(w, far ? &i->insi_faddr.ina_6 : &i->insi_laddr.ina_6, 16);
    say(o, "%08X%08X%08X%08X:%04X", w[0], w[1], w[2], w[3], port);
}

static int seen(uint64_t **all, size_t *n, size_t *room, uint64_t id) {
    for (size_t i = 0; i < *n; i++) if ((*all)[i] == id) return 1;
    if (*n == *room) {
        size_t more = *room ? *room * 2 : 256;
        uint64_t *next = realloc(*all, more * sizeof **all);
        if (!next) return 0;
        *all = next;
        *room = more;
    }
    (*all)[(*n)++] = id;
    return 0;
}

/* The sockets of all processes that we may look into. */
static int sockets(Out *o, int family, int proto) {
    static const char *STATE[] = {"07", "0A", "02", "03", "01", "08", "04", "0B", "09", "05", "06"};
    say(o, "%s", family == AF_UNIX ? "Num RefCount Protocol Flags Type St Inode Path\n" : "  sl  local_address rem_address st tx_queue rx_queue tr tm->when retrnsmt uid timeout inode\n");
    int count, line = 0, *all = pids(&count);
    uint64_t *known = NULL;
    size_t n = 0, room = 0;
    for (int p = 0; p < count; p++) {
        int many;
        struct proc_fdinfo *f = files(all[p], &many);
        for (int i = 0; i < many; i++) {
            struct socket_fdinfo s;
            if (f[i].proc_fdtype != PROX_FDTYPE_SOCKET || proc_pidfdinfo(all[p], f[i].proc_fd, PROC_PIDFDSOCKETINFO, &s, sizeof s) < (int)sizeof s) continue;
            const struct socket_info *x = &s.psi;
            if (x->soi_family != family || (family != AF_UNIX && x->soi_protocol != proto) || seen(&known, &n, &room, x->soi_so)) continue;
            if (family == AF_UNIX) {
                int waits = (x->soi_options & SO_ACCEPTCONN) != 0;
                const struct sockaddr_un *u = &x->soi_proto.pri_un.unsi_addr.ua_sun;
                say(o, "%016llx: 00000002 00000000 %s %04d %s %llu", x->soi_so, waits ? "00010000" : "00000000", x->soi_type, x->soi_proto.pri_un.unsi_conn_so ? "03" : "01", x->soi_so);
                if (u->sun_path[0]) say(o, " %.*s", (int)sizeof u->sun_path, u->sun_path);
                say(o, "\n");
                continue;
            }
            const struct in_sockinfo *a = proto == IPPROTO_TCP ? &x->soi_proto.pri_tcp.tcpsi_ini : &x->soi_proto.pri_in;
            int st = x->soi_proto.pri_tcp.tcpsi_state;
            say(o, "%4d: ", line++);
            address(o, a, family, 0);
            say(o, " ");
            address(o, a, family, 1);
            say(o, " %s 00000000:00000000 00:00000000 00000000 0 0 %llu\n", proto == IPPROTO_TCP ? (st >= 0 && st <= 10 ? STATE[st] : "00") : "07", x->soi_so);
        }
        free(f);
    }
    free(known);
    free(all);
    return 0;
}

static char *route_table(int what, int family, size_t *n) {
    int name[6] = {CTL_NET, PF_ROUTE, 0, family, what, 0};
    for (int i = 0; i < 5; i++) {
        if (sysctl(name, 6, NULL, n, NULL, 0) != 0) return NULL;
        *n += *n / 4 + 1024;
        char *all = malloc(*n);
        if (!all) return NULL;
        if (sysctl(name, 6, all, n, NULL, 0) == 0) return all;
        free(all);
    }
    return NULL;
}

static int traffic(Out *o) {
    size_t n;
    char *all = route_table(NET_RT_IFLIST2, 0, &n), name[IF_NAMESIZE];
    if (!all) return -EIO;
    say(o, "Inter-|   Receive                                                |  Transmit\n face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed\n");
    for (char *p = all; p + sizeof(struct if_msghdr) <= all + n;) {
        struct if_msghdr *h = (struct if_msghdr *)p;
        if (h->ifm_msglen == 0) break;
        if (h->ifm_type == RTM_IFINFO2) {
            struct if_msghdr2 *m = (struct if_msghdr2 *)p;
            if (if_indextoname(m->ifm_index, name)) say(o, "%s: %llu %llu %llu %llu 0 0 0 %llu %llu %llu %llu 0 0 %llu 0 0\n", name, m->ifm_data.ifi_ibytes, m->ifm_data.ifi_ipackets, m->ifm_data.ifi_ierrors,
                m->ifm_data.ifi_iqdrops, m->ifm_data.ifi_imcasts, m->ifm_data.ifi_obytes, m->ifm_data.ifi_opackets, m->ifm_data.ifi_oerrors, m->ifm_data.ifi_collisions);
        }
        p += h->ifm_msglen;
    }
    free(all);
    return 0;
}

/* An address in a route can be cut short: what is not there is 0. */
static void part(const struct sockaddr *s, size_t skip, uint8_t *out, size_t want) {
    memset(out, 0, want);
    if (s && s->sa_len > skip) memcpy(out, (const uint8_t *)s + skip, s->sa_len - skip < want ? s->sa_len - skip : want);
}

/* Not of Linux: the network interfaces with their addresses, as `ip -j -s addr` says it there. */
static int interfaces(Out *o) {
    struct ifaddrs *all, *i, *a;
    if (getifaddrs(&all) != 0) return -errno;
    const char *between = "";
    say(o, "[");
    for (i = all; i; i = i->ifa_next) {
        if (!i->ifa_addr || i->ifa_addr->sa_family != AF_LINK) continue;
        const struct sockaddr_dl *d = (const struct sockaddr_dl *)i->ifa_addr;
        const struct if_data *c = i->ifa_data;
        const uint8_t *m = (const uint8_t *)LLADDR(d);
        int up = (i->ifa_flags & IFF_UP) != 0, runs = (i->ifa_flags & IFF_RUNNING) != 0;
        say(o, "%s{\"ifname\":\"%s\",\"flags\":[%s%s],\"mtu\":%u,\"operstate\":\"%s\",\"address\":\"", between, i->ifa_name, i->ifa_flags & IFF_LOOPBACK ? "\"LOOPBACK\"" : "\"BROADCAST\"",
            up ? ",\"UP\"" : "", c ? c->ifi_mtu : 0, up && runs ? "UP" : "DOWN");
        if (d->sdl_alen == 6) say(o, "%02x:%02x:%02x:%02x:%02x:%02x", m[0], m[1], m[2], m[3], m[4], m[5]);
        say(o, "\",\"addr_info\":[");
        const char *next = "";
        for (a = all; a; a = a->ifa_next) {
            if (!a->ifa_addr || strcmp(a->ifa_name, i->ifa_name) || (a->ifa_addr->sa_family != AF_INET && a->ifa_addr->sa_family != AF_INET6)) continue;
            int family = a->ifa_addr->sa_family, ones = 0;
            size_t skip = family == AF_INET ? offsetof(struct sockaddr_in, sin_addr) : offsetof(struct sockaddr_in6, sin6_addr), size = family == AF_INET ? 4 : 16;
            uint8_t at[16], mask[16];
            char text[INET6_ADDRSTRLEN];
            part(a->ifa_addr, skip, at, size);
            part(a->ifa_netmask, skip, mask, size);
            for (size_t b = 0; b < size * 8 && mask[b / 8] & (0x80 >> (b % 8)); b++) ones++;
            if (family == AF_INET6 && at[0] == 0xfe && (at[1] & 0xc0) == 0x80) at[2] = at[3] = 0;
            say(o, "%s{\"family\":\"%s\",\"local\":\"%s\",\"prefixlen\":%d}", next, family == AF_INET ? "inet" : "inet6", inet_ntop(family, at, text, sizeof text), ones);
            next = ",";
        }
        say(o, "],\"stats64\":{\"rx\":{\"bytes\":%u},\"tx\":{\"bytes\":%u}}}", c ? c->ifi_ibytes : 0, c ? c->ifi_obytes : 0);
        between = ",";
    }
    say(o, "]\n");
    freeifaddrs(all);
    return 0;
}

static int routes(Out *o, int family) {
    size_t n, skip = family == AF_INET ? offsetof(struct sockaddr_in, sin_addr) : offsetof(struct sockaddr_in6, sin6_addr), size = family == AF_INET ? 4 : 16;
    char *all = route_table(NET_RT_DUMP, family, &n), name[IF_NAMESIZE];
    if (!all) return -EIO;
    if (family == AF_INET) say(o, "Iface\tDestination\tGateway\tFlags\tRefCnt\tUse\tMetric\tMask\tMTU\tWindow\tIRTT\n");
    for (char *p = all; p + sizeof(struct rt_msghdr) <= all + n;) {
        struct rt_msghdr *r = (struct rt_msghdr *)p;
        if (r->rtm_msglen == 0) break;
        const struct sockaddr *s[RTAX_MAX] = {0};
        const char *q = (const char *)(r + 1), *end = p + r->rtm_msglen;
        for (int i = 0; i < RTAX_MAX && q < end; i++) if (r->rtm_addrs & (1 << i)) {
            s[i] = (const struct sockaddr *)q;
            q += s[i]->sa_len ? (s[i]->sa_len + 3) & ~3 : 4;
        }
        p += r->rtm_msglen;
        /* RTF_WASCLONED: only a neighbour that was asked for. */
        if (!(r->rtm_flags & RTF_UP) || (r->rtm_flags & (RTF_WASCLONED | RTF_LLINFO)) || !s[RTAX_DST] || !if_indextoname(r->rtm_index, name)) continue;
        uint8_t to[16], by[16], mask[16];
        part(s[RTAX_DST], skip, to, size);
        part(s[RTAX_GATEWAY] && s[RTAX_GATEWAY]->sa_family == family ? s[RTAX_GATEWAY] : NULL, skip, by, size);
        if (r->rtm_flags & RTF_HOST) memset(mask, 0xff, sizeof mask); else part(s[RTAX_NETMASK], skip, mask, size);
        if (family == AF_INET) {
            uint32_t d, g, m;
            memcpy(&d, to, 4); memcpy(&g, by, 4); memcpy(&m, mask, 4);
            say(o, "%s\t%08X\t%08X\t%04X\t0\t0\t0\t%08X\t%u\t0\t0\n", name, d, g, r->rtm_flags & 0xffff, m, r->rtm_rmx.rmx_mtu);
            continue;
        }
        int ones = 0;
        for (int i = 0; i < 128 && mask[i / 8] & (0x80 >> (i % 8)); i++) ones++;
        /* The kernel hides the number of the interface in these. */
        if (to[0] == 0xfe && (to[1] & 0xc0) == 0x80) to[2] = to[3] = 0;
        if (to[0] == 0xff && ((to[1] & 0xf) == 1 || (to[1] & 0xf) == 2)) to[2] = to[3] = 0;
        if (by[0] == 0xfe && (by[1] & 0xc0) == 0x80) by[2] = by[3] = 0;
        for (int i = 0; i < 16; i++) say(o, "%02x", to[i]);
        say(o, " %02x 00000000000000000000000000000000 00 ", ones);
        for (int i = 0; i < 16; i++) say(o, "%02x", by[i]);
        say(o, " 00000000 00000000 00000000 %08x %s\n", r->rtm_flags, name);
    }
    free(all);
    return 0;
}

static int processors(Out *o) {
    natural_t count;
    processor_cpu_load_info_t load;
    mach_msg_type_number_t n;
    mach_port_t host = mach_host_self();
    if (host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &count, (processor_info_array_t *)&load, &n) != KERN_SUCCESS) return -EIO;
    uint64_t sum[4] = {0};
    for (natural_t i = 0; i < count; i++) for (int j = 0; j < 4; j++) sum[j] += load[i].cpu_ticks[j];
    say(o, "cpu  %llu %llu %llu %llu 0 0 0 0 0 0\n", sum[CPU_STATE_USER], sum[CPU_STATE_NICE], sum[CPU_STATE_SYSTEM], sum[CPU_STATE_IDLE]);
    for (natural_t i = 0; i < count; i++) {
        unsigned int *t = load[i].cpu_ticks;
        say(o, "cpu%u %u %u %u %u 0 0 0 0 0 0\n", i, t[CPU_STATE_USER], t[CPU_STATE_NICE], t[CPU_STATE_SYSTEM], t[CPU_STATE_IDLE]);
    }
    vm_deallocate(mach_task_self(), (vm_address_t)load, n * sizeof(integer_t));
    mach_port_deallocate(mach_task_self(), host);
    say(o, "btime %lld\n", boot_second());
    return 0;
}

static int memory(Out *o) {
    vm_statistics64_data_t v;
    mach_msg_type_number_t n = HOST_VM_INFO64_COUNT;
    mach_port_t host = mach_host_self();
    kern_return_t bad = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&v, &n);
    mach_port_deallocate(mach_task_self(), host);
    if (bad != KERN_SUCCESS) return -EIO;
    struct xsw_usage s = {0};
    size_t size = sizeof s;
    sysctlbyname("vm.swapusage", &s, &size, NULL, 0);
    uint64_t kb = (uint64_t)getpagesize() / 1024, total = number("hw.memsize") / 1024;
    /* As the Activity Monitor counts: what programs hold, what the kernel holds, and what is pressed together. */
    uint64_t app = v.internal_page_count > v.purgeable_count ? (v.internal_page_count - v.purgeable_count) * kb : 0;
    uint64_t wired = v.wire_count * kb, pressed = v.compressor_page_count * kb, used = app + wired + pressed;
    say(o, "MemTotal: %llu kB\nMemFree: %llu kB\nMemAvailable: %llu kB\nBuffers: 0 kB\nCached: %llu kB\n", total, (uint64_t)v.free_count * kb, used < total ? total - used : 0, ((uint64_t)v.external_page_count + v.purgeable_count) * kb);
    say(o, "SwapTotal: %llu kB\nSwapFree: %llu kB\nAnonPages: %llu kB\nUnevictable: %llu kB\nZswap: %llu kB\n", s.xsu_total / 1024, s.xsu_avail / 1024, app, wired, pressed);
    return 0;
}

static int mounts(Out *o) {
    struct statfs *all;
    int n = getfsstat(NULL, 0, MNT_NOWAIT);
    if (n <= 0 || !(all = calloc((size_t)n + 8, sizeof *all))) return -EIO;
    n = getfsstat(all, (n + 8) * (int)sizeof *all, MNT_NOWAIT);
    /* MNT_DONTBROWSE: the parts that macOS makes of its own disk, and no places for people. */
    for (int i = 0; i < n; i++) if ((all[i].f_flags & MNT_LOCAL) && (!(all[i].f_flags & MNT_DONTBROWSE) || !strcmp(all[i].f_mntonname, "/"))) {
        say_path(o, all[i].f_mntfromname);
        say(o, " ");
        say_path(o, all[i].f_mntonname);
        say(o, " %s %s 0 0\n", all[i].f_fstypename, all[i].f_flags & MNT_RDONLY ? "ro" : "rw");
    }
    free(all);
    return 0;
}

static int processor_names(Out *o) {
    char model[128];
    words("machdep.cpu.brand_string", model, sizeof model);
    uint64_t threads = number("hw.logicalcpu"), cores = number("hw.physicalcpu");
    for (uint64_t i = 0; i < threads; i++) say(o, "processor\t: %llu\nmodel name\t: %s\nphysical id\t: 0\ncore id\t\t: %llu\n\n", i, model, cores ? i * cores / threads : i);
    return 0;
}

/* Everybody: the files in /etc have only the accounts of the system. */
static pthread_mutex_t people = PTHREAD_MUTEX_INITIALIZER;
static int accounts(Out *o) {
    struct passwd *p;
    pthread_mutex_lock(&people);
    setpwent();
    while ((p = getpwent())) say(o, "%s:x:%u:%u:%s:%s:%s\n", p->pw_name, p->pw_uid, p->pw_gid, p->pw_gecos ? p->pw_gecos : "", p->pw_dir, p->pw_shell);
    endpwent();
    pthread_mutex_unlock(&people);
    return 0;
}
static int groups(Out *o) {
    struct group *g;
    pthread_mutex_lock(&people);
    setgrent();
    while ((g = getgrent())) {
        say(o, "%s:x:%u:", g->gr_name, g->gr_gid);
        for (int i = 0; g->gr_mem && g->gr_mem[i]; i++) say(o, "%s%s", i ? "," : "", g->gr_mem[i]);
        say(o, "\n");
    }
    endgrent();
    pthread_mutex_unlock(&people);
    return 0;
}

/* `pid` of /proc/<pid>/rest or /proc/self/rest. -1: it is no process. */
static int split(const char *p, const char **rest) {
    if (strncmp(p, "/proc/", 6)) return -1;
    p += 6;
    if (!strncmp(p, "self", 4) && (!p[4] || p[4] == '/')) { *rest = p[4] ? p + 5 : ""; return getpid(); }
    char *end;
    if (*p < '0' || *p > '9') return -1;
    long n = strtol(p, &end, 10);
    if ((*end && *end != '/') || n > 0x7fffffff) return -1;
    *rest = *end ? end + 1 : "";
    return (int)n;
}

static int text_of(Out *o, const char *p) {
    const char *rest;
    int pid = split(p, &rest);
    if (pid >= 0) {
        struct kinfo_proc k;
        if (!strcmp(rest, "stat")) return stat_line(o, pid);
        if (!strcmp(rest, "status")) return status_text(o, pid);
        if (!strcmp(rest, "cmdline")) return arguments(o, pid, 0);
        if (!strcmp(rest, "environ")) return arguments(o, pid, 1);
        int bad = process(pid, &k);
        if (bad) return bad;
        if (!strcmp(rest, "comm")) {
            char name[64];
            name_of(pid, &k, name, sizeof name);
            say(o, "%s\n", name);
            return 0;
        }
        if (!strcmp(rest, "io")) {
            struct rusage_info_v2 r;
            if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&r) != 0) return -EACCES;
            say(o, "read_bytes: %llu\nwrite_bytes: %llu\n", r.ri_diskio_bytesread, r.ri_diskio_byteswritten);
            return 0;
        }
        return -ENOENT;
    }
    if (!strcmp(p, "/etc/passwd")) return accounts(o);
    if (!strcmp(p, "/etc/group")) return groups(o);
    p += strncmp(p, "/proc/", 6) ? 0 : 6;
    if (!strcmp(p, "stat")) return processors(o);
    if (!strcmp(p, "meminfo")) return memory(o);
    if (!strcmp(p, "mounts")) return mounts(o);
    if (!strcmp(p, "cpuinfo")) return processor_names(o);
    if (!strcmp(p, "net/dev")) return traffic(o);
    if (!strcmp(p, "net/ip.json")) return interfaces(o);
    if (!strcmp(p, "net/tcp")) return sockets(o, AF_INET, IPPROTO_TCP);
    if (!strcmp(p, "net/tcp6")) return sockets(o, AF_INET6, IPPROTO_TCP);
    if (!strcmp(p, "net/udp")) return sockets(o, AF_INET, IPPROTO_UDP);
    if (!strcmp(p, "net/udp6")) return sockets(o, AF_INET6, IPPROTO_UDP);
    if (!strcmp(p, "net/unix")) return sockets(o, AF_UNIX, 0);
    if (!strcmp(p, "net/route")) return routes(o, AF_INET);
    if (!strcmp(p, "net/ipv6_route")) return routes(o, AF_INET6);
    if (!strcmp(p, "uptime")) {
        struct timeval t;
        int64_t start = boot_second();
        gettimeofday(&t, NULL);
        say(o, "%lld.%02d 0.00\n", t.tv_sec - start, (int)(t.tv_usec / 10000));
        return 0;
    }
    if (!strcmp(p, "loadavg")) {
        double l[3] = {0};
        getloadavg(l, 3);
        say(o, "%.2f %.2f %.2f 0/0 0\n", l[0], l[1], l[2]);
        return 0;
    }
    if (!strcmp(p, "pressure/memory")) {
        /* 1: enough, 2: it gets less, 4: far too little. As shares of time that fall where our programs draw those lines. */
        uint64_t level = number("kern.memorystatus_vm_pressure_level");
        if (!level) return -ENOENT;
        const char *some = level >= 4 ? "50.00" : level >= 2 ? "20.00" : "0.00";
        say(o, "some avg10=%s avg60=%s avg300=%s total=0\nfull avg10=0.00 avg60=0.00 avg300=0.00 total=0\n", some, some, some);
        return 0;
    }
    if (!strcmp(p, "sys/kernel/hostname") || !strcmp(p, "sys/kernel/osrelease")) {
        char v[256];
        words(!strcmp(p, "sys/kernel/hostname") ? "kern.hostname" : "kern.osrelease", v, sizeof v);
        say(o, "%s\n", v);
        return 0;
    }
    return -ENOENT;
}

static int names_of(Out *o, const char *p) {
    size_t l = strlen(p);
    int count;
    if (!strcmp(p, "/proc") || !strcmp(p, "/proc/")) {
        int *all = pids(&count);
        if (!all) return -ENOMEM;
        for (int i = 0; i < count; i++) if (all[i] > 0) say(o, "%d\n", all[i]);
        free(all);
        return 0;
    }
    const char *rest;
    int pid = split(p, &rest);
    if (pid < 0 || l < 3 || (strcmp(rest, "fd") && strcmp(rest, "fd/"))) return -ENOENT;
    struct kinfo_proc k;
    int bad = process(pid, &k);
    if (bad) return bad;
    struct proc_fdinfo *f = files(pid, &count);
    if (!f) return -EACCES;
    for (int i = 0; i < count; i++) say(o, "%d\n", f[i].proc_fd);
    free(f);
    return 0;
}

static int leads_to(Out *o, const char *p) {
    const char *rest;
    int pid = split(p, &rest);
    if (pid < 0) return -ENOENT;
    if (!strcmp(rest, "exe")) {
        char path[PROC_PIDPATHINFO_MAXSIZE];
        /* Ourselves: where we were started, also when another file stands there since. The kernel then does not know it any more. */
        if (pid == getpid()) {
            char from[PROC_PIDPATHINFO_MAXSIZE], real[1025];
            uint32_t size = sizeof from;
            if (_NSGetExecutablePath(from, &size) == 0 && from[0] == '/' && realpath(from, real)) { put(o, real, strlen(real)); return 0; }
        }
        int n = proc_pidpath(pid, path, sizeof path);
        if (n <= 0) return errno == ESRCH ? -ENOENT : -(errno ? errno : ENOENT);
        put(o, path, (size_t)n);
        return 0;
    }
    if (!strcmp(rest, "cwd")) {
        struct proc_vnodepathinfo v;
        if (proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &v, sizeof v) < (int)sizeof v) return -EACCES;
        put(o, v.pvi_cdir.vip_path, strnlen(v.pvi_cdir.vip_path, sizeof v.pvi_cdir.vip_path));
        return 0;
    }
    if (strncmp(rest, "fd/", 3) || rest[3] < '0' || rest[3] > '9') return -ENOENT;
    int fd = atoi(rest + 3), count, type = -1;
    struct proc_fdinfo *f = files(pid, &count);
    for (int i = 0; i < count; i++) if (f[i].proc_fd == fd) type = (int)f[i].proc_fdtype;
    free(f);
    if (type == PROX_FDTYPE_SOCKET) {
        struct socket_fdinfo s;
        if (proc_pidfdinfo(pid, fd, PROC_PIDFDSOCKETINFO, &s, sizeof s) < (int)sizeof s) return -ENOENT;
        say(o, "socket:[%llu]", s.psi.soi_so);
        return 0;
    }
    if (type == PROX_FDTYPE_VNODE) {
        struct vnode_fdinfowithpath v;
        if (proc_pidfdinfo(pid, fd, PROC_PIDFDVNODEPATHINFO, &v, sizeof v) < (int)sizeof v) return -ENOENT;
        put(o, v.pvip.vip_path, strnlen(v.pvip.vip_path, sizeof v.pvip.vip_path));
        return 0;
    }
    if (type < 0) return -ENOENT;
    say(o, "%s", type == PROX_FDTYPE_PIPE ? "pipe:[0]" : type == PROX_FDTYPE_KQUEUE ? "anon_inode:[kqueue]" : "anon_inode:[other]");
    return 0;
}

static int64_t with(int (*f)(Out *, const char *), const uint8_t *p, size_t n, uint8_t *out, size_t cap) {
    char path[1024];
    if (n >= sizeof path) return -ENAMETOOLONG;
    memcpy(path, p, n);
    path[n] = 0;
    Out o = {out, cap, 0};
    int bad = f(&o, path);
    return bad ? bad : (int64_t)o.len;
}
int64_t hero_mac_proc_read(const uint8_t *p, size_t n, uint8_t *out, size_t cap) { return with(text_of, p, n, out, cap); }
int64_t hero_mac_proc_list(const uint8_t *p, size_t n, uint8_t *out, size_t cap) { return with(names_of, p, n, out, cap); }
int64_t hero_mac_proc_link(const uint8_t *p, size_t n, uint8_t *out, size_t cap) { return with(leads_to, p, n, out, cap); }
#endif
