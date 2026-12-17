use std::{env, fs, thread, time::Instant};

fn correlation(signal: &[f64], lag: usize) -> f64 {
    signal.iter().zip(&signal[lag..]).map(|(a, b)| a * b).sum()
}

fn parallel(signal: &[f64], max_lag: usize) -> Vec<f64> {
    let count = max_lag + 1;
    let workers = thread::available_parallelism().map(|n| n.get()).unwrap_or(1).min(count);
    let chunk = (count - 1) / workers + 1;
    thread::scope(|scope| {
        let handles: Vec<_> = (0..count).step_by(chunk).map(|start| {
            let end = (start + chunk).min(count);
            scope.spawn(move || (start..end).map(|lag| correlation(signal, lag)).collect::<Vec<_>>())
        }).collect();
        handles.into_iter().flat_map(|h| h.join().unwrap()).collect()
    })
}

fn main() {
    let args: Vec<_> = env::args().collect();
    assert_eq!(args.len(), 3, "Usage: ./autocorr signal.txt max_lag");
    let signal: Vec<f64> = fs::read_to_string(&args[1]).unwrap().split_whitespace()
        .map(|s| s.parse().unwrap()).collect();
    let max_lag: usize = args[2].parse().unwrap();
    assert!(!signal.is_empty() && max_lag < signal.len() && signal.iter().all(|v| v.is_finite()));
    let start = Instant::now();
    let sequential: Vec<_> = (0..=max_lag).map(|lag| correlation(&signal, lag)).collect();
    let sequential_time = start.elapsed();
    let start = Instant::now();
    let result = parallel(&signal, max_lag);
    let parallel_time = start.elapsed();
    for (lag, value) in result.iter().enumerate() {
        println!("{}: {:.6}", lag, value);
    }
    println!("Equal: {}", sequential == result);
    println!("Sequential: {:?}", sequential_time);
    println!("Parallel: {:?}", parallel_time);
}
