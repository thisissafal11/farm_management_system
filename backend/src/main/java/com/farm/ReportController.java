package com.farm;

import java.time.LocalDate;
import java.util.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.*;
import static com.farm.Resource.*;

@RestController
@RequestMapping("/api/v2/farms/{farm}")
class ReportController {
    private final FarmStore store;
    private final JdbcTemplate db;

    ReportController(FarmStore store, JdbcTemplate db) {
        this.store = store;
        this.db = db;
    }

    @GetMapping("/dashboard")
    Map<String, Object> dashboard(@PathVariable long farm) {
        store.access(farm, false);
        var result = new LinkedHashMap<String, Object>();
        for (Resource r : values()) {
            result.put(r.path(), db.queryForObject("select count(*) from (" + r.query + ") records", Long.class, farm));
        }
        result.put("openTasks", db.queryForObject("""
                select count(*) from task where farm_id=? and status in ('OPEN','IN_PROGRESS')
                """, Long.class, farm));
        result.put("nextTasks", db.query(TASKS.query + """
                 and t.status in ('OPEN','IN_PROGRESS')
                 order by t.due_at asc nulls last, t.id desc limit 5
                """, ROW, farm));
        result.put("lowStock", db.query("select * from (" + INVENTORY.query +
                ") items where balance<=reorder_level order by name", ROW, farm));
        result.put("healthChecks", db.query(HEALTH.query + """
                 and t.next_check<=dateadd('DAY',7,current_date)
                 and not exists (select 1 from livestock_health h where h.livestock_id=t.livestock_id
                 and (h.check_date>t.check_date or (h.check_date=t.check_date and h.id>t.id)))
                 and l.status='ACTIVE' order by t.next_check
                """, ROW, farm));
        return result;
    }

    @GetMapping("/reports")
    Map<String, Object> reports(@PathVariable long farm, @RequestParam LocalDate from, @RequestParam LocalDate to) {
        store.access(farm, false);
        if (to.isBefore(from)) throw FarmStore.invalid("End date precedes start date");
        var totals = db.query("""
                select currency,
                sum(case when k.kind='INCOME' then amount else 0 end) as income,
                sum(case when k.kind='EXPENSE' then amount else 0 end) as expenses,
                sum(case when k.kind='INCOME' then amount else -amount end) as net
                from finance_transaction t join finance_category k on k.id=t.category_id
                where t.farm_id=? and transaction_date between ? and ?
                group by currency order by currency
                """, ROW, farm, from, to);
        var breakdown = db.query("""
                select currency,k.kind,k.name as category,sum(amount) as amount
                from finance_transaction t join finance_category k on k.id=t.category_id
                where t.farm_id=? and transaction_date between ? and ?
                group by currency,k.kind,k.name order by currency,k.kind,k.name
                """, ROW, farm, from, to);
        var harvests = db.query("""
                select k.name as crop_type,h.unit,sum(h.quantity) as quantity
                from harvest h join crop c on c.id=h.crop_id join field f on f.id=c.field_id
                join crop_type k on k.id=c.crop_type_id
                where f.farm_id=? and h.harvest_date between ? and ?
                group by k.name,h.unit order by k.name,h.unit
                """, ROW, farm, from, to);
        return Map.of("totals", totals, "categories", breakdown, "harvests", harvests);
    }
}
