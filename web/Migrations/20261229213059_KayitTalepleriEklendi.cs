using System;
using Microsoft.EntityFrameworkCore.Migrations;
using Npgsql.EntityFrameworkCore.PostgreSQL.Metadata;

#nullable disable

namespace StokTakip.Migrations
{
    /// <inheritdoc />
    public partial class KayitTalepleriEklendi : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "KayitTalepleri",
                columns: table => new
                {
                    Id = table.Column<int>(type: "integer", nullable: false)
                        .Annotation("Npgsql:ValueGenerationStrategy", NpgsqlValueGenerationStrategy.IdentityByDefaultColumn),
                    AdSoyad = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    IletisimNumarasi = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    Eposta = table.Column<string>(type: "character varying(150)", maxLength: 150, nullable: false),
                    Durum = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    TalepTarihi = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    OlusturulanKullaniciAdi = table.Column<string>(type: "character varying(150)", maxLength: 150, nullable: true),
                    OlusturulanVarsayilanSifre = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: true),
                    IslemTarihi = table.Column<DateTime>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_KayitTalepleri", x => x.Id);
                });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "KayitTalepleri");
        }
    }
}
