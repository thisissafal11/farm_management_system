package com.farm;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.sql.Statement;
import java.math.BigDecimal;
import java.util.*;
@RestController
@RequestMapping("/api/v2/farms")
public class FarmStructureController {
 private final JdbcTemplate db;
 public FarmStructureController(JdbcTemplate db){this.db=db;}
 public record FarmInput(String name,String location,BigDecimal area){}
 public record FieldInput(String name,BigDecimal area,String soilType){}
 private void validate(String name,BigDecimal area){if(name==null||name.isBlank()||name.length()>150||area!=null&&area.signum()<0)throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid name or area");}
 private void exists(long id){if(db.queryForObject("SELECT COUNT(*) FROM farm WHERE id=?",Long.class,id)==0)throw new ResponseStatusException(HttpStatus.NOT_FOUND);}
 @GetMapping public List<Map<String,Object>> farms(){return db.queryForList("SELECT * FROM farm ORDER BY id DESC");}
 @PostMapping @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> add(@RequestBody FarmInput x){
 validate(x.name(),x.area());var key=new GeneratedKeyHolder();
 db.update(c->{var p=c.prepareStatement("INSERT INTO farm(name,location,area) VALUES(?,?,?)",Statement.RETURN_GENERATED_KEYS);p.setString(1,x.name());p.setString(2,x.location());p.setBigDecimal(3,x.area());return p;},key);
 return db.queryForMap("SELECT * FROM farm WHERE id=?",key.getKey().longValue());}
 @PutMapping("/{id}") public Map<String,Object> update(@PathVariable long id,@RequestBody FarmInput x){validate(x.name(),x.area());exists(id);db.update("UPDATE farm SET name=?,location=?,area=? WHERE id=?",x.name(),x.location(),x.area(),id);return db.queryForMap("SELECT * FROM farm WHERE id=?",id);}
 @GetMapping("/{id}/fields") public List<Map<String,Object>> fields(@PathVariable long id){exists(id);return db.queryForList("SELECT * FROM field WHERE farm_id=? ORDER BY id DESC",id);}
 @PostMapping("/{id}/fields") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> field(@PathVariable long id,@RequestBody FieldInput x){exists(id);validate(x.name(),x.area());var key=new GeneratedKeyHolder();db.update(c->{var p=c.prepareStatement("INSERT INTO field(farm_id,name,area,soil_type) VALUES(?,?,?,?)",Statement.RETURN_GENERATED_KEYS);p.setLong(1,id);p.setString(2,x.name());p.setBigDecimal(3,x.area());p.setString(4,x.soilType());return p;},key);return db.queryForMap("SELECT * FROM field WHERE id=?",key.getKey().longValue());}
}
