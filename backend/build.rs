// `sqlx::migrate!` incrusta los .sql al compilar; sin esto, Cargo no
// recompilaría al añadir una migración nueva.
fn main() {
    println!("cargo:rerun-if-changed=migrations");
}
