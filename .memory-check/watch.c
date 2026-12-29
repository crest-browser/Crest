// watch <pid> <ContentFilter folder> <seconds>: the app's memory footprint every 5 ms, and what was converted when.
#include <dirent.h>
#include <libproc.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>
static int holds(const char *folder, const char *sub, const char *end) {
    char path[2048]; snprintf(path, sizeof path, "%s/%s", folder, sub);
    DIR *d = opendir(path); if (!d) return 0;
    int found = 0; struct dirent *e;
    while ((e = readdir(d))) { size_t n = strlen(e->d_name), m = strlen(end); if (n > m && !strcmp(e->d_name + n - m, end)) found = 1; }
    closedir(d); return found;
}
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
int main(int c, char **a) {
    int pid = atoi(a[1]); double start = now(), length = atof(a[3]), next = 0; struct rusage_info_v4 r = {0};
    unsigned long long making = 0, after = 0, at = 0, atDone = 0; double rules = -1, engine = -1;
    while (now() - start < length) {
        if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&r)) { printf("THE APP ENDED after %.1fs\n", now() - start); break; }
        double t = now() - start; int done = rules >= 0 && engine >= 0;
        if (done) { if (r.ri_phys_footprint > after) after = r.ri_phys_footprint; }
        else if (r.ri_phys_footprint > making) making = r.ri_phys_footprint;
        if (rules < 0 && holds(a[2], "rules", ".count")) rules = t;
        if (engine < 0 && holds(a[2], "engine", ".dat")) engine = t;
        if (!done && rules >= 0 && engine >= 0) atDone = r.ri_phys_footprint;
        if (t >= next) { printf("%.1f:%llu ", t, r.ri_phys_footprint >> 20); next += t < 10 ? 0.5 : 5; }
        at = r.ri_phys_footprint; usleep(5000);
    }
    printf("\nRESULT rules after %.1fs, engine filter after %.1fs, peak until both were made %llu MB, then %llu MB, peak later %llu MB, at the end %llu MB, lifetime peak %llu MB\n",
        rules, engine, making >> 20, atDone >> 20, after >> 20, at >> 20, (unsigned long long)r.ri_lifetime_max_phys_footprint >> 20);
}
