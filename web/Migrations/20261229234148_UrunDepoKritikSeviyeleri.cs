using Microsoft.EntityFrameworkCore.Migrations;
using Npgsql.EntityFrameworkCore.PostgreSQL.Metadata;

#nullable disable

namespace StokTakip.Migrations
{
    /// <inheritdoc />
    public partial class UrunDepoKritikSeviyeleri : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "UrunDepoKritikleri",
                columns: table => new
                {
                    Id = table.Column<int>(type: "integer", nullable: false)
                        .Annotation("Npgsql:ValueGenerationStrategy", NpgsqlValueGenerationStrategy.IdentityByDefaultColumn),
                    UrunId = table.Column<int>(type: "integer", nullable: false),
                    DepoId = table.Column<int>(type: "integer", nullable: false),
                    KritikStokSeviyesi = table.Column<int>(type: "integer", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_UrunDepoKritikleri", x => x.Id);
                    table.ForeignKey(
                        name: "FK_UrunDepoKritikleri_Depolar_DepoId",
                        column: x => x.DepoId,
                        principalTable: "Depolar",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_UrunDepoKritikleri_Urunler_UrunId",
                        column: x => x.UrunId,
                        principalTable: "Urunler",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_UrunDepoKritikleri_DepoId",
                table: "UrunDepoKritikleri",
                column: "DepoId");

            migrationBuilder.CreateIndex(
                name: "IX_UrunDepoKritikleri_UrunId_DepoId",
                table: "UrunDepoKritikleri",
                columns: new[] { "UrunId", "DepoId" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "UrunDepoKritikleri");
        }
    }
}
