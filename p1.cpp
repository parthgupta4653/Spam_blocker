#include <bits/stdc++.h>
using namespace std;

struct Process {
    int pid;
    int arrival;
    int burst;
    int remaining;
    int start;
    int finish;
    int waiting;
    int response;
    bool started;
};

struct Queue {
    int data[1000];
    int front, rear;
};

void initQueue(Queue &q) {
    q.front = 0;
    q.rear = 0;
}

bool isEmpty(Queue &q) {
    return q.front == q.rear;
}

void push(Queue &q, int x) {
    q.data[q.rear++] = x;
}

int pop(Queue &q) {
    if (isEmpty(q)) return -1;
    return q.data[q.front++];
}

vector<Process> read_processes(const string &filename) {
    ifstream file(filename);
    if (!file.is_open()) {
        cerr << "Could not open processFile\n";
        exit(1);
    }

    int n;
    file >> n;
    vector<Process> processes(n);

    for (int i = 0; i < n; i++) {
        file >> processes[i].arrival >> processes[i].burst;
        processes[i].pid = i + 1;
        processes[i].remaining = processes[i].burst;
        processes[i].start = -1;
        processes[i].finish = 0;
        processes[i].waiting = 0;
        processes[i].response = -1;
        processes[i].started = false;
    }
    return processes;
}

void print_results(const vector<Process> &p) {
    double total_wait = 0, total_resp = 0;
    cout << "\nProcess\tAT\tBT\tWT\tRT\n";
    for (auto &pr : p) {
        cout << "P" << pr.pid << "\t" << pr.arrival << "\t" << pr.burst
             << "\t" << pr.waiting << "\t" << pr.response << "\n";
        total_wait += pr.waiting;
        total_resp += pr.response;
    }
    cout << "\nAverage Waiting Time = " << fixed << setprecision(2) << total_wait / p.size();
    cout << "\nAverage Response Time = " << fixed << setprecision(2) << total_resp / p.size() << "\n";
}

void fcfs(vector<Process> processes) {
    cout << "\n--- FCFS Scheduling ---\n";

    int n = processes.size();
    int time = 0, completed = 0;
    Queue ready;
    initQueue(ready);

    vector<bool> done(n, false);

    while (completed < n) {
        // Add newly arrived processes
        for (int i = 0; i < n; i++) {
            if (!done[i] && processes[i].arrival <= time) {
                push(ready, i);
                done[i] = true;
                cout << "Time " << time << ": P" << processes[i].pid << " arrived (added to queue)\n";
            }
        }

        if (isEmpty(ready)) {
            cout << "Time " << time << ": CPU Idle\n";
            time++;
            continue;
        }

        int id = pop(ready);
        auto &pr = processes[id];

        if (time < pr.arrival) time = pr.arrival;

        pr.start = time;
        pr.response = pr.start - pr.arrival;
        cout << "Time " << time << ": P" << pr.pid << " started execution\n";

        time += pr.burst;
        pr.finish = time;
        pr.waiting = pr.finish - pr.arrival - pr.burst;
        cout << "Time " << time << ": P" << pr.pid << " finished execution\n";

        completed++;
    }

    print_results(processes);
}

void srtf(vector<Process> processes) {
    cout << "\n--- SRTF Scheduling ---\n";

    int n = processes.size();
    int complete = 0, time = 0;
    vector<bool> arrived(n,false);

    auto cmp = [&](int a, int b) {
        if (processes[a].remaining == processes[b].remaining)
            return processes[a].arrival > processes[b].arrival;
        return processes[a].remaining > processes[b].remaining;
    };
    priority_queue<int, vector<int>, decltype(cmp)> pq(cmp);

    while (complete < n) {
        for (int i = 0; i < n; i++) {
            if (processes[i].arrival <= time && !arrived[i]) {
                pq.push(i);
                arrived[i] = true;
                cout << "Time " << time << ": P" << processes[i].pid << " arrived\n";
            }
        }

        if (pq.empty()) {
            cout << "Time " << time << ": CPU Idle\n";
            time++;
            continue;
        }

        int id = pq.top();
        pq.pop();

        if (!processes[id].started) {
            processes[id].start = time;
            processes[id].response = time - processes[id].arrival;
            processes[id].started = true;
        }

        processes[id].remaining--;
        cout << "Time " << time << ": CPU running P" << processes[id].pid << "\n";
        time++;

        if (processes[id].remaining == 0) {
            complete++;
            processes[id].finish = time;
            processes[id].waiting = processes[id].finish - processes[id].arrival;
            //done[id] = true;
            cout << "Time " << time << ": P" << processes[id].pid << " finished\n";
        } 
        else {
            pq.push(id);
        }
    }

    print_results(processes);
}

int main() {
    string filename = "process_file";
    auto processes = read_processes(filename);

    fcfs(processes);

    processes = read_processes(filename);
    srtf(processes);

    return 0;
}