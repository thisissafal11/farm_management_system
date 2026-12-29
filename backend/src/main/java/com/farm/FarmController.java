package com.farm;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.util.*;
@RestController @RequestMapping("/api")
public class FarmController {
 private final FarmRepository repo;
 private static final Set<String> MODULES=Set.of("farms","fields","crops","livestock","health","inventory","tasks","activities","finance");
 public FarmController(FarmRepository repo){this.repo=repo;}
 private void check(String m){if(!MODULES.contains(m))throw new ResponseStatusException(HttpStatus.NOT_FOUND);}
 private FarmRecord find(String m,Long id){check(m);return repo.findById(id).filter(x->m.equals(x.module)).orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND));}
 private void validate(FarmRecord x){if(x.name==null||x.name.isBlank())throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Name required");}
 @GetMapping("/{module}") public List<FarmRecord> list(@PathVariable String module){check(module);return repo.findByModuleOrderByIdDesc(module);}
 @PostMapping("/{module}") @ResponseStatus(HttpStatus.CREATED) public FarmRecord add(@PathVariable String module,@RequestBody FarmRecord x){check(module);validate(x);x.id=null;x.module=module;return repo.save(x);}
 @PutMapping("/{module}/{id}") public FarmRecord edit(@PathVariable String module,@PathVariable Long id,@RequestBody FarmRecord x){find(module,id);validate(x);x.id=id;x.module=module;return repo.save(x);}
 @DeleteMapping("/{module}/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) public void delete(@PathVariable String module,@PathVariable Long id){repo.delete(find(module,id));}
 @GetMapping("/dashboard") public Map<String,Integer> dashboard(){Map<String,Integer> result=new TreeMap<>();for(String m:MODULES)result.put(m,repo.findByModuleOrderByIdDesc(m).size());return result;}
}
