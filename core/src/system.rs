use crate::calc::format_number;
use serde_json::{json, Value};
use std::collections::VecDeque;

const WINDOW_MS: u64 = 60_000;
const CONTINUOUS_MS: u64 = 2_500;
const QUIET_NETWORK: f64 = 64_000.0;
const SKIPPED_INTERFACES: &[&str] = &["lo", "veth", "docker", "br-", "virbr"];

#[derive(Clone, Copy)]
struct Counters {
    at_ms: u64,
    cpu_busy: u64,
    cpu_total: u64,
    received: u64,
    sent: u64,
}

#[derive(Clone, Copy)]
struct Point {
    at_ms: u64,
    cpu: Option<f64>,
    memory: Option<f64>,
    down: Option<f64>,
    up: Option<f64>,
}

#[derive(Default)]
pub struct System {
    last: Option<Counters>,
    points: VecDeque<Point>,
    memory_used: u64,
    memory_total: u64,
}

pub struct Sources {
    pub stat: String,
    pub meminfo: String,
    pub net_dev: String,
}

impl Sources {
    pub fn read() -> Sources {
        let read = |path: &str| std::fs::read_to_string(path).unwrap_or_default();
        Sources { stat: read("/proc/stat"), meminfo: read("/proc/meminfo"), net_dev: read("/proc/net/dev") }
    }
}

impl System {
    pub fn sample(&mut self, at_ms: u64, sources: &Sources) {
        if self.last.is_some_and(|last| at_ms <= last.at_ms) {
            return;
        }
        let (cpu_busy, cpu_total) = cpu_counters(&sources.stat).unwrap_or_default();
        let (received, sent) = network_counters(&sources.net_dev);
        let now = Counters { at_ms, cpu_busy, cpu_total, received, sent };
        let previous = self.last.replace(now).filter(|last| at_ms - last.at_ms <= CONTINUOUS_MS);
        let memory = memory_bytes(&sources.meminfo);
        if let Some((used, total)) = memory {
            (self.memory_used, self.memory_total) = (used, total);
        }
        let seconds = |last: &Counters| (at_ms - last.at_ms) as f64 / 1000.0;
        self.points.push_back(Point {
            at_ms,
            cpu: previous.and_then(|last| {
                let total = now.cpu_total.checked_sub(last.cpu_total).filter(|total| *total > 0)?;
                Some(now.cpu_busy.saturating_sub(last.cpu_busy) as f64 / total as f64)
            }),
            memory: memory.map(|(used, total)| used as f64 / total.max(1) as f64),
            down: previous.map(|last| now.received.saturating_sub(last.received) as f64 / seconds(&last)),
            up: previous.map(|last| now.sent.saturating_sub(last.sent) as f64 / seconds(&last)),
        });
        while self.points.front().is_some_and(|point| at_ms - point.at_ms > WINDOW_MS) {
            self.points.pop_front();
        }
    }

    pub fn payload(&self, now_ms: u64) -> Value {
        let age = |point: &Point| now_ms.saturating_sub(point.at_ms) as f64 / 1000.0;
        let series = |pick: fn(&Point) -> Option<f64>| -> Vec<Value> { self.points.iter().filter_map(|p| Some(json!([age(p), pick(p)?]))).collect() };
        let latest = |pick: fn(&Point) -> Option<f64>| self.points.iter().rev().find_map(pick);
        let peak = self.points.iter().flat_map(|p| [p.down, p.up]).flatten().fold(QUIET_NETWORK, f64::max);
        let network: Vec<Value> = self
            .points
            .iter()
            .filter_map(|p| Some(json!([age(p), p.down? / peak, p.up? / peak])))
            .collect();
        json!({
            "id": 0,
            "group": "system",
            "window": WINDOW_MS / 1000,
            "cpu": {
                "value": latest(|p| p.cpu).map(|cpu| format!("{}%", (cpu * 100.0).round())).unwrap_or_default(),
                "points": series(|p| p.cpu),
            },
            "memory": {
                "value": if self.memory_total > 0 { format!("{} GB", format_number(&format!("{}", self.memory_used as f64 / 1e9), Some(2))) } else { String::new() },
                "points": series(|p| p.memory),
            },
            "network": {
                "down": latest(|p| p.down).map(rate).unwrap_or_default(),
                "up": latest(|p| p.up).map(rate).unwrap_or_default(),
                "points": network,
            },
        })
    }
}

fn rate(bytes_per_second: f64) -> String {
    let (value, unit) = match bytes_per_second {
        b if b >= 1e9 => (b / 1e9, "GB/s"),
        b if b >= 1e6 => (b / 1e6, "MB/s"),
        b => (b / 1e3, "kB/s"),
    };
    let digits = if value < 10.0 && unit != "kB/s" { 1 } else { 0 };
    format!("{} {unit}", format_number(&format!("{value}"), Some(digits)))
}

fn cpu_counters(stat: &str) -> Option<(u64, u64)> {
    let fields: Vec<u64> = stat.lines().next()?.strip_prefix("cpu ")?.split_whitespace().take(8).filter_map(|f| f.parse().ok()).collect();
    if fields.len() < 5 {
        return None;
    }
    let total: u64 = fields.iter().sum();
    let idle = fields[3] + fields[4];
    Some((total - idle, total))
}

fn memory_bytes(meminfo: &str) -> Option<(u64, u64)> {
    let field = |name: &str| -> Option<u64> {
        let line = meminfo.lines().find(|line| line.starts_with(name))?;
        line[name.len()..].trim_start_matches(':').split_whitespace().next()?.parse::<u64>().ok().map(|kib| kib * 1024)
    };
    let total = field("MemTotal")?;
    Some((total.saturating_sub(field("MemAvailable")?), total))
}

fn network_counters(net_dev: &str) -> (u64, u64) {
    net_dev
        .lines()
        .skip(2)
        .filter_map(|line| {
            let (name, counters) = line.split_once(':')?;
            let name = name.trim();
            if SKIPPED_INTERFACES.iter().any(|skipped| name.starts_with(skipped)) {
                return None;
            }
            let fields: Vec<u64> = counters.split_whitespace().filter_map(|f| f.parse().ok()).collect();
            Some((*fields.first()?, *fields.get(8)?))
        })
        .fold((0, 0), |(rx, tx), (r, t)| (rx + r, tx + t))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sources(cpu: [u64; 4], used_kib: u64, received: u64, sent: u64) -> Sources {
        let [user, system, idle, iowait] = cpu;
        Sources {
            stat: format!("cpu  {user} 0 {system} {idle} {iowait} 0 0 0 0 0\ncpu0 1 2 3 4 5 6 7 8 9 10\n"),
            meminfo: format!("MemTotal:       16000000 kB\nMemFree:          100 kB\nMemAvailable:   {} kB\n", 16_000_000 - used_kib),
            net_dev: format!(
                "Inter-|   Receive\n face |bytes packets\n    lo: 999999 1 0 0 0 0 0 0 999999 1 0 0 0 0 0 0\n  eth0: {received} 10 0 0 0 0 0 0 {sent} 10 0 0 0 0 0 0\nveth12: 5000 1 0 0 0 0 0 0 5000 1 0 0 0 0 0 0\n"
            ),
        }
    }

    #[test]
    fn samples_cpu_memory_and_network_from_proc() {
        let mut system = System::default();
        system.sample(1_000, &sources([100, 100, 700, 100], 8_000_000, 1_000_000, 200_000));
        system.sample(2_000, &sources([150, 150, 750, 150], 8_500_000, 1_847_000, 806_000));
        let payload = system.payload(2_000);
        assert_eq!(payload["cpu"]["value"], "50%");
        assert_eq!(payload["cpu"]["points"], json!([[0.0, 0.5]]));
        assert_eq!(payload["memory"]["value"], "8.70 GB");
        assert_eq!(payload["network"]["down"], "847 kB/s");
        assert_eq!(payload["network"]["up"], "606 kB/s");
        assert_eq!(payload["network"]["points"], json!([[0.0, 1.0, 606.0 / 847.0]]));
        system.sample(3_000, &sources([150, 150, 750, 150], 8_500_000, 1_848_000, 806_000));
        assert_eq!(system.payload(3_000)["network"]["points"][1], json!([0.0, 1_000.0 / 847_000.0, 0.0]));
    }

    #[test]
    fn a_closed_launcher_leaves_a_gap_instead_of_averaging_over_it() {
        let mut system = System::default();
        system.sample(1_000, &sources([100, 100, 700, 100], 8_000_000, 0, 0));
        system.sample(2_000, &sources([200, 100, 700, 100], 8_000_000, 0, 0));
        system.sample(30_000, &sources([900, 100, 700, 100], 8_000_000, 0, 0));
        system.sample(31_000, &sources([900, 100, 800, 100], 8_000_000, 0, 0));
        let ages: Vec<f64> = system.payload(31_000)["cpu"]["points"].as_array().unwrap().iter().map(|p| p[0].as_f64().unwrap()).collect();
        assert_eq!(ages, [29.0, 0.0]);
    }

    #[test]
    fn history_keeps_one_minute() {
        let mut system = System::default();
        for second in 0..120 {
            system.sample(second * 1000, &sources([second, 0, second, 0], 1, 0, 0));
        }
        assert_eq!(system.payload(119_000)["memory"]["points"].as_array().unwrap().len(), 61);
    }

    #[test]
    fn rates_switch_units() {
        assert_eq!(rate(512.0), "1 kB/s");
        assert_eq!(rate(2_400_000.0), "2.4 MB/s");
        assert_eq!(rate(48_000_000.0), "48 MB/s");
    }
}
