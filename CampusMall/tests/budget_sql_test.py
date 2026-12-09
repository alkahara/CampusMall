import sqlite3
import re
import unittest
from pathlib import Path

SOURCE = (Path(__file__).parents[1] / 'entry/src/main/ets/data/BudgetRepository.ets').read_text(encoding='utf-8')

class BudgetTests(unittest.TestCase):
    def test_actual_repository_queries(self):
        db = sqlite3.connect(':memory:')
        db.executescript('CREATE TABLE budgets(user_id INTEGER,month TEXT,amount INTEGER,PRIMARY KEY(user_id,month)); CREATE TABLE orders(user_id INTEGER,status TEXT,total_cents INTEGER,paid_at INTEGER);')
        queries = re.findall(r"'((?:SELECT|INSERT)[^']+)'", SOURCE)
        save = next(s for s in queries if s.startswith('INSERT'))
        read = next(s for s in queries if s.startswith('SELECT amount'))
        db.execute(save,(1,'2026-11',100000))
        db.execute(save,(2,'2026-12',50000))
        self.assertEqual(db.execute(read,(1,'2026-12')).fetchone()[0],100000)
        self.assertIsNone(db.execute(read,(1,'2026-10')).fetchone())
        db.execute(save,(1,'2026-12',80000))
        self.assertEqual(db.execute(read,(1,'2026-12')).fetchone()[0],80000)
        self.assertEqual(db.execute(read,(1,'2026-11')).fetchone()[0],100000)
        db.executemany('INSERT INTO orders VALUES (?,?,?,?)',[(1,'paid',100,10),(1,'pending',200,11),(1,'cancelled',300,12),(2,'paid',400,13),(1,'paid',500,20),(1,'paid',600,0)])
        spend = next(s for s in re.findall(r'"(SELECT[^\"]+)"', SOURCE) if s.startswith('SELECT COALESCE'))
        self.assertEqual(db.execute(spend,(1,10,20)).fetchone()[0],100)
        self.assertEqual(db.execute(spend,(1,20,30)).fetchone()[0],500)
        self.assertEqual(db.execute(spend,(3,10,20)).fetchone()[0],0)

if __name__ == '__main__':
    unittest.main()
