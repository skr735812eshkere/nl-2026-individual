(require '[clojure.string :as str])

(defn parse-graph [path]
  (let [lines (->> (slurp path) str/split-lines (map str/trim)
                   (remove #(or (str/blank? %) (str/starts-with? % "c"))))
        rows (map #(str/split % #"\s+") lines)
        headers (filter #(= "p" (first %)) rows)
        edges (filter #(= "e" (first %)) rows)]
    (when-not (and (= 1 (count headers)) (= (count rows) (+ 1 (count edges))))
      (throw (ex-info "Invalid DIMACS records" {})))
    (let [[_ format n-text m-text :as header] (first headers)]
      (when-not (and (= 4 (count header)) (= format "edge"))
        (throw (ex-info "Expected p edge n m" {})))
      (let [n (Long/parseLong n-text)
            m (Long/parseLong m-text)
            pairs (mapv (fn [[_ a b :as row]]
                          (when-not (= 3 (count row)) (throw (ex-info "Invalid edge" {})))
                          [(Long/parseLong a) (Long/parseLong b)]) edges)]
        (when-not (and (>= n 0) (>= m 0) (= m (count pairs))
                       (every? (fn [[a b]] (and (<= 1 a n) (<= 1 b n))) pairs))
          (throw (ex-info "Invalid graph size or vertex number" {})))
        [n pairs]))))

(defn graphml [n edges]
  (str/join "\n"
    (concat ["<?xml version=\"1.0\" encoding=\"UTF-8\"?>"
             "<graphml xmlns=\"http://graphml.graphdrawing.org/xmlns\">"
             "  <graph id=\"G\" edgedefault=\"undirected\">"]
            (for [v (range 1 (inc n))] (format "    <node id=\"n%d\"/>" v))
            (map-indexed (fn [i [a b]] (format "    <edge id=\"e%d\" source=\"n%d\" target=\"n%d\"/>" (inc i) a b)) edges)
            ["  </graph>" "</graphml>" ""])))

(let [[input output & extra] *command-line-args*]
  (when (or (nil? input) (nil? output) (seq extra))
    (throw (ex-info "Usage: clojure main.clj input.dimacs output.graphml" {})))
  (let [[n edges] (parse-graph input)]
    (spit output (graphml n edges))
    (println "Vertices:" n "Edges:" (count edges))))
