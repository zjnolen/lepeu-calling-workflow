rule haplotype_caller_gvcf:
    input:
        # single or list of bam files
        bam="<results>/bams/dedup/{sample}_{mapper}.cram",
        bai="<results>/bams/dedup/{sample}_{mapper}.cram.crai",
        intervals="<results>/ref/chunks/chunk{chunk}.bed",
        ref=f"<results>/ref/{genome}",
        fai=f"<results>/ref/{genome}.fai",
        dict=f"<results>/ref/{genome_noext}.dict",
    output:
        gvcf=temp(
            "<results>/bcfs/gatk/sample_gvcfs/{sample}_{mapper}_gatk_chunk{chunk}.g.vcf.gz"
        ),
    log:
        "<logs>/gatk/haplotypecaller/{sample}_{mapper}_chunk{chunk}.log",
    threads: 4
    resources:
        runtime="2d",
    wrapper:
        "v9.19.3/bio/gatk/haplotypecaller"


rule haplotype_caller_gvcf_gpu:
    input:
        bam="<results>/bams/dedup/{sample}_{mapper}.cram",
        bai="<results>/bams/dedup/{sample}_{mapper}.cram.crai",
        ref=f"<results>/ref/{genome}",
        fai=f"<results>/ref/{genome}.fai",
        dict=f"<results>/ref/{genome_noext}.dict",
    output:
        gvcf=temp("<results>/bcfs/gatk/sample_gvcfs/{sample}_{mapper}_gatk.g.vcf.gz"),
    log:
        "<logs>/gatk/haplotypecaller-gatk/{sample}_{mapper}.log",
    benchmark:
        "<benchmarks>/gatk/haplotypecaller-gatk/{sample}_{mapper}.log"
    container:
        "docker://nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
    threads: 48
    resources:
        gpu=1,
        runtime="1h",
    shell:
        """
        pbrun haplotypecaller --ref {input.ref} --in-bam {input.bam} --gvcf \
            --num-htvc-threads {threads} --tmp-dir {resources.tmpdir} \
            --out-variants {output.gvcf} 2>{log}
        """


if "gatk-gpu" in config["callers"]:

    rule genomics_db_import:
        input:
            gvcfs=expand(
                "<results>/bcfs/gatk/sample_gvcfs/{sample}_{{mapper}}_gatk.g.vcf.gz",
                sample=samples.index.tolist(),
            ),
            intervals="<results>/ref/chunks/chunk{chunk}.bed",
            ref=f"<results>/ref/{genome}",
            fai=f"<results>/ref/{genome}.fai",
        output:
            db=temp(
                directory("<results>/bcfs/gatk/genomicsdbs/{mapper}_gatk_chunk{chunk}")
            ),
        log:
            "<logs>/gatk/genomicsdbimport_{mapper}_chunk{chunk}.log",
        threads: 2
        resources:
            mem_mb=lambda wildcards, input: max([input.size_mb * 1.6, 200]),
            runtime="6h",
        wrapper:
            "v9.19.3/bio/gatk/genomicsdbimport"

else:

    rule genomics_db_import:
        input:
            gvcfs=expand(
                "<results>/bcfs/gatk/sample_gvcfs/{sample}_{{mapper}}_gatk_chunk{{chunk}}.g.vcf.gz",
                sample=samples.index.tolist(),
            ),
            intervals="<results>/ref/chunks/chunk{chunk}.bed",
            ref=f"<results>/ref/{genome}",
            fai=f"<results>/ref/{genome}.fai",
        output:
            db=temp(
                directory("<results>/bcfs/gatk/genomicsdbs/{mapper}_gatk_chunk{chunk}")
            ),
        log:
            "<logs>/gatk/genomicsdbimport_{mapper}_chunk{chunk}.log",
        threads: 2
        resources:
            mem_mb=lambda wildcards, input: max([input.size_mb * 1.6, 200]),
            runtime="6h",
        wrapper:
            "v9.19.3/bio/gatk/genomicsdbimport"


rule genotype_gvcfs:
    input:
        genomicsdb="<results>/bcfs/gatk/genomicsdbs/{mapper}_gatk_chunk{chunk}",
        intervals="<results>/ref/chunks/chunk{chunk}.bed",
        ref=f"<results>/ref/{genome}",
        fai=f"<results>/ref/{genome}.fai",
    output:
        vcf=temp("<results>/bcfs/gatk/chunks/{mapper}_gatk_chunk{chunk}.vcf.gz"),
    log:
        "<logs>/gatk/genotypegvcfs_{mapper}_chunk{chunk}.log",
    resources:
        runtime="6h",
    params:
        extra="--all-sites",
    wrapper:
        "v9.19.3/bio/gatk/genotypegvcfs"
