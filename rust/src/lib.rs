use std::collections::{HashMap, VecDeque};
use std::sync::{Condvar, Mutex};

#[derive(Default)]
struct State {
    tuples: HashMap<String, VecDeque<String>>,
}

pub struct TupleSpace {
    state: Mutex<State>,
    cv: Condvar,
}

impl TupleSpace {
    pub fn new() -> Self {
        Self {
            state: Mutex::new(State::default()),
            cv: Condvar::new(),
        }
    }

    pub fn wr(&self, key: String, value: String) {
        let mut st = self.state.lock().expect("mutex poisoned");
        st.tuples.entry(key).or_default().push_back(value);
        self.cv.notify_all();
    }

    pub fn rd(&self, key: &str) -> String {
        let mut st = self.state.lock().expect("mutex poisoned");
        loop {
            if let Some(queue) = st.tuples.get(key) {
                if let Some(v) = queue.front() {
                    return v.clone();
                }
            }
            st = self.cv.wait(st).expect("mutex poisoned");
        }
    }

    pub fn in_(&self, key: &str) -> String {
        let mut st = self.state.lock().expect("mutex poisoned");
        loop {
            if let Some(queue) = st.tuples.get_mut(key) {
                if let Some(v) = queue.pop_front() {
                    return v;
                }
            }
            st = self.cv.wait(st).expect("mutex poisoned");
        }
    }

    pub fn ex(&self, key_in: &str, key_out: &str, svc_id: i32) -> bool {
        let mut st = self.state.lock().expect("mutex poisoned");
        let input = loop {
            if let Some(queue) = st.tuples.get_mut(key_in) {
                if let Some(v) = queue.pop_front() {
                    break v;
                }
            }
            st = self.cv.wait(st).expect("mutex poisoned");
        };

        let output = match apply_service(svc_id, &input) {
            Some(v) => v,
            None => return false,
        };

        st.tuples
            .entry(key_out.to_string())
            .or_default()
            .push_back(output);
        self.cv.notify_all();
        true
    }
}

fn apply_service(svc_id: i32, input: &str) -> Option<String> {
    match svc_id {
        1 => Some(input.to_uppercase()),
        2 => Some(input.chars().rev().collect()),
        3 => Some(input.chars().count().to_string()),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::TupleSpace;
    use std::sync::mpsc;
    use std::sync::Arc;
    use std::thread;
    use std::time::Duration;

    #[test]
    fn tuple_space_operations() {
        let ts = Arc::new(TupleSpace::new());

        ts.wr("k".to_string(), "v1".to_string());
        ts.wr("k".to_string(), "v2".to_string());

        assert_eq!(ts.rd("k"), "v1");
        assert_eq!(ts.in_("k"), "v1");
        assert_eq!(ts.in_("k"), "v2");

        let (tx, rx) = mpsc::channel();
        let ts_block = Arc::clone(&ts);
        thread::spawn(move || {
            let v = ts_block.rd("wait");
            tx.send(v).expect("send failed");
        });

        assert!(rx.recv_timeout(Duration::from_millis(100)).is_err());
        ts.wr("wait".to_string(), "ready".to_string());
        assert_eq!(
            rx.recv_timeout(Duration::from_secs(1)).expect("timeout"),
            "ready"
        );

        ts.wr("in1".to_string(), "abc".to_string());
        assert!(ts.ex("in1", "out1", 1));
        assert_eq!(ts.rd("out1"), "ABC");

        ts.wr("in2".to_string(), "xyz".to_string());
        assert!(!ts.ex("in2", "out2", 99));
    }
}
