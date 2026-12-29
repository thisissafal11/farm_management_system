package com.farm;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.core.userdetails.*;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import java.util.Locale;

@Configuration
class SecurityConfig {
    @Bean
    PasswordEncoder passwords() {
        return new BCryptPasswordEncoder(12);
    }

    static String email(String value) {
        return value.strip().toLowerCase(Locale.ROOT);
    }

    @Bean
    UserDetailsService users(JdbcTemplate db) {
        return input -> db.query("select email, password_hash from farm_user where email = ?",
                (rs, row) -> User.withUsername(rs.getString(1)).password(rs.getString(2))
                        .roles("USER").build(), email(input))
                .stream().findFirst().orElseThrow(() -> new UsernameNotFoundException("Unknown user"));
    }

    @Bean
    SecurityFilterChain api(HttpSecurity http) throws Exception {
        return http
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/api/v2/auth/register", "/api/v2/auth/csrf", "/error").permitAll()
                        .anyRequest().authenticated())
                .requestCache(cache -> cache.disable())
                .exceptionHandling(errors -> errors.authenticationEntryPoint((req, res, e) -> res.setStatus(401)))
                .formLogin(form -> form.loginProcessingUrl("/api/v2/auth/login").usernameParameter("email")
                        .successHandler((req, res, user) -> res.setStatus(204))
                        .failureHandler((req, res, e) -> res.setStatus(401)).permitAll())
                .logout(logout -> logout.logoutUrl("/api/v2/auth/logout")
                        .logoutSuccessHandler((req, res, user) -> res.setStatus(204)))
                .build();
    }
}
