package com.farm;

import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.math.BigDecimal;
import java.util.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import static org.springframework.http.HttpStatus.*;

@RestController
@RequestMapping("/api/v2/farms")
@Transactional
class FarmStructureController {
    private final FarmStore store;
    private final JdbcTemplate db;

    FarmStructureController(FarmStore store, JdbcTemplate db) {
        this.store = store;
        this.db = db;
    }

    record FarmInput(@NotBlank @Size(max=150) String name, @Size(max=255) String location,
                     @PositiveOrZero @Digits(integer=11, fraction=3) BigDecimal area) {}
    record MemberInput(@NotBlank @Email String email, @NotNull @Pattern(regexp="EDITOR|VIEWER") String role) {}

    private static final String FARMS = """
            select f.id "id", f.name "name", f.location "location", f.area "area", m.role "role"
            from farm f join farm_membership m on f.id=m.farm_id where m.user_id=?
            """;

    @GetMapping
    List<Map<String, Object>> farms() {
        return db.queryForList(FARMS + " order by f.id desc", store.userId());
    }

    @GetMapping("/{farm}")
    Map<String, Object> get(@PathVariable long farm) {
        return db.queryForList(FARMS + " and f.id=?", store.userId(), farm)
                .stream().findFirst().orElseThrow(FarmStore::missing);
    }

    @PostMapping
    @ResponseStatus(CREATED)
    Map<String, Object> add(@Valid @RequestBody FarmInput input) {
        var values = new LinkedHashMap<String, Object>();
        values.put("name", input.name().strip());
        values.put("location", input.location());
        values.put("area", input.area());
        long farm = store.insert("farm", values);
        db.update("insert into farm_membership(farm_id,user_id,role) values(?,?,'OWNER')", farm, store.userId());
        return get(farm);
    }

    @PutMapping("/{farm}")
    Map<String, Object> update(@PathVariable long farm, @Valid @RequestBody FarmInput input) {
        store.owner(farm);
        db.update("update farm set name=?,location=?,area=? where id=?",
                input.name().strip(), input.location(), input.area(), farm);
        return get(farm);
    }

    @DeleteMapping("/{farm}")
    @ResponseStatus(NO_CONTENT)
    void delete(@PathVariable long farm) {
        store.owner(farm);
        db.update("delete from farm_membership where farm_id=?", farm);
        // Foreign keys prevent deletion of non-empty farms. A failure also rolls back membership deletion.
        db.update("delete from farm where id=?", farm);
    }

    @GetMapping("/{farm}/members")
    List<Map<String, Object>> members(@PathVariable long farm) {
        store.access(farm, false);
        return db.queryForList("""
                select u.id "id",u.name "name",u.email "email",m.role "role"
                from farm_membership m join farm_user u on m.user_id=u.id
                where m.farm_id=? order by u.name
                """, farm);
    }

    @PostMapping("/{farm}/members")
    @ResponseStatus(CREATED)
    void addMember(@PathVariable long farm, @Valid @RequestBody MemberInput input) {
        store.owner(farm);
        int added = db.update("""
                insert into farm_membership(farm_id,user_id,role)
                select ?,id,? from farm_user where email=?
                """, farm, input.role(), SecurityConfig.email(input.email()));
        if (added == 0) throw FarmStore.invalid("Ask this person to register first.");
    }

    @PutMapping("/{farm}/members/{id}")
    @ResponseStatus(NO_CONTENT)
    void changeRole(@PathVariable long farm, @PathVariable long id, @Valid @RequestBody MemberInput input) {
        store.owner(farm);
        if (db.update("""
                update farm_membership set role=? where farm_id=? and user_id=? and role<>'OWNER'
                and user_id=(select id from farm_user where email=?)
                """, input.role(), farm, id, SecurityConfig.email(input.email())) == 0) throw FarmStore.missing();
    }

    @DeleteMapping("/{farm}/members/{id}")
    @ResponseStatus(NO_CONTENT)
    void removeMember(@PathVariable long farm, @PathVariable long id) {
        store.owner(farm);
        if (db.update("delete from farm_membership where farm_id=? and user_id=? and role<>'OWNER'", farm, id) == 0) {
            throw FarmStore.missing();
        }
        db.update("update task set assigned_to=null where farm_id=? and assigned_to=?", farm, id);
    }
}
