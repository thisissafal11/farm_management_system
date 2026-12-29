package com.farm;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
public interface FarmRepository extends JpaRepository<FarmRecord,Long> { List<FarmRecord> findByModuleOrderByIdDesc(String module); }
