package com.farm;
import jakarta.persistence.*;
import java.math.BigDecimal;
@Entity public class FarmRecord {
 @Id @GeneratedValue(strategy=GenerationType.IDENTITY) public Long id;
 @Column(nullable=false) public String module;
 @Column(nullable=false) public String name;
 public String status;
 public String notes;
 public BigDecimal quantity;
 public String unit;
}
