import { useEffect, useState } from "react";
import { Play, LoaderCircle, AlertTriangle, CheckCircle2, ShieldCheck, Activity, RefreshCw, FileWarning, Code2 } from "lucide-react";

function App() {
  const [audit, setAudit] = useState(null)
  const [scanning, setScanning] = useState(false);
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  const fetchAudit = async () => {
    try {
      setLoading(true)
      setError(null)
      const response = await fetch('http://localhost:8080/api/audit')
      if (!response.ok) throw new Error(`Backend returned ${response.status}`)
      setAudit(await response.json())
    } catch (err) {
      setError(err.message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    fetchAudit()
  }, [])

  if (loading) {

  const runScan = async () => {
    try {
      setScanning(true);

      const response = await fetch("http://localhost:8080/api/scan", {
        method: "POST",
      });

      const result = await response.json();

      if (!response.ok) {
        throw new Error(result.message || "Security scan failed.");
      }

      await fetchAudit();

      if (result.exitCode === 0) {
        alert("Security scan completed successfully.");
      } else {
        alert(
          "Security scan finished with warnings/errors. Check the dashboard findings."
        );
      }
    } catch (error) {
      console.error("Scan error:", error);
      alert(
        error.message ||
        "Unable to run the security scan. Make sure the Spring Boot backend is running."
      );
    } finally {
      setScanning(false);
    }
  };

  return (
      <div className="min-h-screen bg-slate-950 flex items-center justify-center">
        <div className="text-center">
          <RefreshCw className="mx-auto mb-4 h-8 w-8 animate-spin text-cyan-400" />
          <p className="text-slate-300">Loading security audit...</p>
        </div>
      </div>
    )
  }

  if (error) {
    return (
      <div className="min-h-screen bg-slate-950 flex items-center justify-center p-6">
        <div className="max-w-md rounded-2xl border border-red-500/30 bg-red-500/10 p-6 text-center">
          <AlertTriangle className="mx-auto mb-4 h-10 w-10 text-red-400" />
          <h1 className="text-xl font-semibold text-white">Backend connection failed</h1>
          <p className="mt-2 text-sm text-red-200">{error}</p>
          <button
            onClick={fetchAudit}
            className="flex items-center gap-2 rounded-lg border border-slate-700 px-4 py-2 text-sm text-slate-300 hover:bg-slate-800"
          >
            <RefreshCw className="h-4 w-4" />
            Refresh
          </button>
        </div>
      </div>
    )
  }

  const summary = audit?.findings_summary ?? {}
  const findings = audit?.findings ?? []
  const stages = audit?.stages ?? []

  return (
    <div className="min-h-screen bg-slate-950 text-slate-100">

      <header className="border-b border-slate-800 bg-slate-950/90">
        <div className="mx-auto flex max-w-7xl items-center justify-between px-6 py-5">
          <div className="flex items-center gap-3">
            <div className="rounded-xl bg-cyan-500/10 p-2">
              <ShieldCheck className="h-7 w-7 text-cyan-400" />
            </div>
            <div>
              <h1 className="text-xl font-bold">Smart Contract Security Dashboard</h1>
              <p className="text-sm text-slate-400">Deployment Lifecycle Security Analysis</p>
            </div>
          </div>

          <div className="flex items-center gap-3">
            <button
              onClick={runScan}
              disabled={scanning}
              className="inline-flex items-center gap-2 rounded-xl bg-blue-600 px-4 py-2.5 text-sm font-semibold text-white shadow-lg shadow-blue-900/20 transition hover:bg-blue-500 disabled:cursor-not-allowed disabled:opacity-60"
            >
              {scanning ? (
                <>
                  <LoaderCircle size={17} className="animate-spin" />
                  Running Security Scan...
                </>
              ) : (
                <>
                  <Play size={17} />
                  Run Security Scan
                </>
              )}
            </button>

            <button
              onClick={fetchAudit}
              disabled={scanning}
              className="flex items-center gap-2 rounded-lg border border-slate-700 px-4 py-2 text-sm text-slate-300 hover:bg-slate-800 disabled:opacity-60"
            >
              <RefreshCw className="h-4 w-4" />
              Refresh
            </button>
          </div>
        </div>
      </header>

      <main className="mx-auto max-w-7xl px-6 py-8">

        <section className="mb-8">
          <p className="text-sm text-slate-400">Research Project</p>
          <h2 className="mt-1 max-w-4xl text-2xl font-bold">{audit.project}</h2>
          <p className="mt-2 text-sm text-slate-500">
            Last analysis: {new Date(audit.timestamp).toLocaleString()}
          </p>
        </section>

        <section className="mb-8">
          <div className="rounded-2xl border border-emerald-500/20 bg-emerald-500/10 p-6">
            <div className="flex items-center gap-4">
              <div className="rounded-full bg-emerald-500/10 p-3">
                <CheckCircle2 className="h-7 w-7 text-emerald-400" />
              </div>
              <div>
                <p className="text-sm text-slate-400">Security Pipeline Status</p>
                <p className="mt-1 text-2xl font-bold text-emerald-400">{audit.overall_status}</p>
                <p className="mt-1 text-sm text-slate-400">Pipeline execution completed successfully.</p>
              </div>
            </div>
          </div>
        </section>

        <section className="mb-8">
          <div className="mb-4 flex items-center gap-2">
            <Activity className="h-5 w-5 text-cyan-400" />
            <h2 className="text-lg font-semibold">Security Findings</h2>
          </div>

          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
            <FindingCard label="Critical" value={summary.critical} className="border-red-500/30 bg-red-500/10" />
            <FindingCard label="High" value={summary.high} className="border-orange-500/30 bg-orange-500/10" />
            <FindingCard label="Medium" value={summary.medium} className="border-yellow-500/30 bg-yellow-500/10" />
            <FindingCard label="Low" value={summary.low} className="border-blue-500/30 bg-blue-500/10" />
            <FindingCard label="Informational" value={summary.informational} className="border-slate-700 bg-slate-900" />
          </div>
        </section>

        <section className="mb-10">
          <h2 className="mb-4 text-lg font-semibold">Deployment Lifecycle Stages</h2>

          <div className="grid gap-4 md:grid-cols-2">
            {stages.map((stage) => (
              <div key={stage.id} className="rounded-2xl border border-slate-800 bg-slate-900 p-5">
                <div className="flex items-start justify-between gap-4">
                  <div>
                    <p className="text-xs font-medium uppercase tracking-wider text-slate-500">
                      {stage.id.replace('_', ' ')}
                    </p>
                    <h3 className="mt-2 font-semibold text-white">{stage.name}</h3>
                    <p className="mt-2 text-sm leading-6 text-slate-400">{stage.description}</p>
                  </div>

                  <span className="flex shrink-0 items-center gap-1.5 rounded-full bg-emerald-500/10 px-3 py-1 text-xs font-medium text-emerald-400">
                    <CheckCircle2 className="h-3.5 w-3.5" />
                    {stage.status}
                  </span>
                </div>
              </div>
            ))}
          </div>
        </section>


        {/* SECURITY TESTING METRICS */}
        <section className="mb-10">

          <div className="mb-4 flex items-center gap-2">
            <ShieldCheck className="h-5 w-5 text-cyan-400" />
            <div>
              <h2 className="text-lg font-semibold">
                Security Testing Metrics
              </h2>
              <p className="text-sm text-slate-500">
                Results from the implemented lifecycle security tests
              </p>
            </div>
          </div>

          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">

            <MetricCard
              title="Unit Tests"
              value={`${audit.unitTests?.passed ?? 0}/${audit.unitTests?.total ?? 0}`}
              subtitle="EconomicTest"
            />

            <MetricCard
              title="Proxy Tests"
              value={`${audit.upgradeAnalysis?.passed ?? 0}/${audit.upgradeAnalysis?.total ?? 0}`}
              subtitle="ProxyUpgradeTest"
            />

            <MetricCard
              title="Invariant Tests"
              value={`${audit.invariantTesting?.passed ?? 0}/${audit.invariantTesting?.total ?? 0}`}
              subtitle="EconomicInvariantTest"
            />

            <MetricCard
              title="Adversarial Tests"
              value={`${audit.adversarialTesting?.passed ?? 0}/${audit.adversarialTesting?.total ?? 0}`}
              subtitle="AdversarialWorkloadTest"
            />

          </div>

          {/* TEST SUITE DETAILS */}
          <div className="mt-6 grid gap-4 lg:grid-cols-2">

            <div className="rounded-2xl border border-slate-800 bg-slate-900 p-6">

              <h3 className="font-semibold text-white">
                Unit Test Results
              </h3>

              <p className="mt-1 text-sm text-slate-500">
                {audit.unitTests?.contract ?? 'EconomicVault'}
              </p>

              <div className="mt-4 space-y-3">

                {(audit.unitTests?.tests ?? []).map((test) => (
                  <div
                    key={test.name}
                    className="flex items-center justify-between rounded-xl bg-slate-950 p-4"
                  >
                    <div>
                      <p className="text-sm font-medium text-slate-200">
                        {test.name}
                      </p>

                      {test.gas != null && (
                        <p className="mt-1 text-xs text-slate-500">
                          Gas: {test.gas.toLocaleString()}
                        </p>
                      )}
                    </div>

                    <span className="flex items-center gap-1.5 text-xs font-medium text-emerald-400">
                      <CheckCircle2 className="h-4 w-4" />
                      {test.status}
                    </span>
                  </div>
                ))}

              </div>
            </div>


            <div className="rounded-2xl border border-slate-800 bg-slate-900 p-6">

              <h3 className="font-semibold text-white">
                Proxy Upgrade Verification
              </h3>

              <p className="mt-1 text-sm text-slate-500">
                {audit.upgradeAnalysis?.architecture ?? 'Proxy upgrade security'}
              </p>

              <div className="mt-4 space-y-3">

                {(audit.upgradeAnalysis?.verified_properties ?? []).map((property) => (
                  <div
                    key={property}
                    className="flex items-start gap-3 rounded-xl bg-slate-950 p-3"
                  >
                    <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-emerald-400" />

                    <p className="text-sm text-slate-300">
                      {property}
                    </p>
                  </div>
                ))}

              </div>
            </div>

          </div>


          {/* INVARIANT + ADVERSARIAL */}
          <div className="mt-6 grid gap-4 lg:grid-cols-2">

            <div className="rounded-2xl border border-slate-800 bg-slate-900 p-6">

              <h3 className="font-semibold text-white">
                Economic Invariant Testing
              </h3>

              <div className="mt-4 grid grid-cols-2 gap-3">

                <MetricSmall
                  label="Passed"
                  value={audit.invariantTesting?.passed ?? 0}
                />

                <MetricSmall
                  label="Failed"
                  value={audit.invariantTesting?.failed ?? 0}
                />

                <MetricSmall
                  label="Runs / Invariant"
                  value={audit.invariantTesting?.runs_per_invariant ?? 0}
                />

                <MetricSmall
                  label="Calls / Invariant"
                  value={audit.invariantTesting?.calls_per_invariant ?? 0}
                />

              </div>

              <div className="mt-5 space-y-2">

                {(audit.invariantTesting?.verified_invariants ?? []).map((item) => (
                  <div
                    key={item}
                    className="flex items-center gap-2 text-sm text-slate-300"
                  >
                    <CheckCircle2 className="h-4 w-4 text-emerald-400" />
                    {formatDetector(item)}
                  </div>
                ))}

              </div>

            </div>


            <div className="rounded-2xl border border-slate-800 bg-slate-900 p-6">

              <h3 className="font-semibold text-white">
                Adversarial Workloads
              </h3>

              <div className="mt-4 grid grid-cols-3 gap-3">

                <MetricSmall
                  label="Passed"
                  value={audit.adversarialTesting?.passed ?? 0}
                />

                <MetricSmall
                  label="Failed"
                  value={audit.adversarialTesting?.failed ?? 0}
                />

                <MetricSmall
                  label="Total"
                  value={audit.adversarialTesting?.total ?? 0}
                />

              </div>

              <div className="mt-5 space-y-2">

                {(audit.adversarialTesting?.evaluated_scenarios ?? []).map((item) => (
                  <div
                    key={item}
                    className="flex items-start gap-2 text-sm text-slate-300"
                  >
                    <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-emerald-400" />
                    {formatDetector(item)}
                  </div>
                ))}

              </div>

            </div>

          </div>


          {/* GAS METRICS */}
          <div className="mt-6 rounded-2xl border border-slate-800 bg-slate-900 p-6">

            <div className="flex items-center justify-between">

              <div>
                <h3 className="font-semibold text-white">
                  Gas Metrics
                </h3>

                <p className="mt-1 text-sm text-slate-500">
                  Recorded execution gas statistics
                </p>
              </div>

              <Activity className="h-5 w-5 text-cyan-400" />

            </div>


            <div className="mt-5 overflow-x-auto">

              <table className="w-full text-left text-sm">

                <thead>
                  <tr className="border-b border-slate-800 text-xs uppercase tracking-wider text-slate-500">
                    <th className="px-3 py-3">Contract</th>
                    <th className="px-3 py-3">Function</th>
                    <th className="px-3 py-3">Min</th>
                    <th className="px-3 py-3">Average</th>
                    <th className="px-3 py-3">Median</th>
                    <th className="px-3 py-3">Max</th>
                    <th className="px-3 py-3">Calls</th>
                  </tr>
                </thead>

                <tbody>

                  {Object.entries(audit.gasMetrics ?? {}).flatMap(
                    ([contract, functions]) =>
                      Object.entries(functions ?? {}).map(
                        ([functionName, metric]) => (
                          <tr
                            key={`${contract}-${functionName}`}
                            className="border-b border-slate-800/60"
                          >
                            <td className="px-3 py-3 text-slate-300">
                              {contract}
                            </td>

                            <td className="px-3 py-3 font-medium text-white">
                              {functionName}
                            </td>

                            <td className="px-3 py-3 text-slate-400">
                              {metric.min?.toLocaleString()}
                            </td>

                            <td className="px-3 py-3 text-slate-400">
                              {metric.avg?.toLocaleString()}
                            </td>

                            <td className="px-3 py-3 text-slate-400">
                              {metric.median?.toLocaleString()}
                            </td>

                            <td className="px-3 py-3 text-slate-400">
                              {metric.max?.toLocaleString()}
                            </td>

                            <td className="px-3 py-3 text-slate-400">
                              {metric.calls}
                            </td>
                          </tr>
                        )
                      )
                  )}

                </tbody>

              </table>

            </div>

          </div>


          {/* MYTHRIL */}
          <div className="mt-6 rounded-2xl border border-yellow-500/20 bg-yellow-500/5 p-6">

            <div className="flex items-start gap-4">

              <AlertTriangle className="mt-1 h-5 w-5 shrink-0 text-yellow-400" />

              <div>

                <h3 className="font-semibold text-white">
                  Optional Mythril Analysis
                </h3>

                <p className="mt-1 text-sm text-yellow-200/70">
                  Symbolic analysis is optional and does not determine the mandatory pipeline status.
                </p>

                <div className="mt-4 grid gap-3 sm:grid-cols-3">

                  <MetricSmall
                    label="Status"
                    value={audit.mythril?.status ?? 'N/A'}
                  />

                  <MetricSmall
                    label="Issues"
                    value={audit.mythril?.issues?.length ?? 0}
                  />

                  <MetricSmall
                    label="Duration"
                    value={
                      audit.mythril?.duration_seconds != null
                        ? `${audit.mythril.duration_seconds}s`
                        : 'N/A'
                    }
                  />

                </div>

              </div>

            </div>

          </div>

        </section>

        <section className="pb-10">
          <div className="mb-4 flex items-center gap-2">
            <FileWarning className="h-5 w-5 text-cyan-400" />
            <div>
              <h2 className="text-lg font-semibold">Detailed Security Findings</h2>
              <p className="text-sm text-slate-500">
                Findings generated by the security analysis pipeline
              </p>
            </div>
          </div>

          <div className="space-y-4">
            {findings.map((finding, index) => (
              <FindingDetails key={`${finding.detector}-${index}`} finding={finding} />
            ))}
          </div>

          {findings.length === 0 && (
            <div className="rounded-2xl border border-slate-800 bg-slate-900 p-8 text-center">
              <ShieldCheck className="mx-auto mb-3 h-8 w-8 text-slate-500" />
              <p className="text-slate-400">No security findings were returned by the pipeline.</p>
            </div>
          )}
        </section>

      </main>
    </div>
  )
}


function MetricCard({ title, value, subtitle }) {
  return (
    <div className="rounded-2xl border border-slate-800 bg-slate-900 p-5">
      <p className="text-sm text-slate-400">{title}</p>
      <p className="mt-2 text-3xl font-bold text-white">{value}</p>
      <p className="mt-1 text-xs text-slate-500">{subtitle}</p>
    </div>
  )
}

function MetricSmall({ label, value }) {
  return (
    <div className="rounded-xl bg-slate-950 p-4">
      <p className="text-xs uppercase tracking-wider text-slate-500">
        {label}
      </p>
      <p className="mt-1 text-lg font-semibold text-slate-200">
        {value}
      </p>
    </div>
  )
}

function FindingCard({ label, value, className }) {
  return (
    <div className={`rounded-2xl border p-5 ${className}`}>
      <p className="text-sm text-slate-400">{label}</p>
      <p className="mt-2 text-3xl font-bold text-white">{value ?? 0}</p>
    </div>
  )
}

function FindingDetails({ finding }) {
  const impact = String(finding.impact ?? 'Informational')

  return (
    <div className="rounded-2xl border border-slate-800 bg-slate-900 p-6">

      <div className="flex flex-col gap-4 lg:flex-row lg:items-start lg:justify-between">
        <div className="flex items-start gap-4">
          <div className="rounded-xl bg-slate-800 p-3">
            <Code2 className="h-5 w-5 text-cyan-400" />
          </div>

          <div>
            <h3 className="font-semibold text-white">
              {formatDetector(finding.detector)}
            </h3>
            <p className="mt-1 text-sm text-slate-500">
              {finding.source ?? 'Security Analysis'}
            </p>
          </div>
        </div>

        <span className={`w-fit rounded-full border px-3 py-1 text-xs font-semibold ${getImpactStyle(impact)}`}>
          {impact}
        </span>
      </div>

      <div className="mt-5 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <DetailItem label="Source" value={finding.source} />
        <DetailItem label="Contract" value={finding.contract} />
        <DetailItem label="Confidence" value={finding.confidence} />
        <DetailItem
          label="Lines"
          value={finding.lines?.length ? finding.lines.join(', ') : 'Not specified'}
        />
      </div>

      {finding.description && (
        <div className="mt-5 rounded-xl border border-slate-800 bg-slate-950 p-4">
          <p className="mb-2 text-xs font-medium uppercase tracking-wider text-slate-500">
            Description
          </p>
          <p className="text-sm leading-6 text-slate-300">
            {finding.description}
          </p>
        </div>
      )}

    </div>
  )
}

function DetailItem({ label, value }) {
  return (
    <div className="rounded-xl bg-slate-950 p-4">
      <p className="text-xs uppercase tracking-wider text-slate-500">{label}</p>
      <p className="mt-1 break-words text-sm font-medium text-slate-200">
        {value ?? 'Not available'}
      </p>
    </div>
  )
}

function getImpactStyle(impact) {
  const value = impact.toLowerCase()

  if (value === 'critical') return 'border-red-500/40 bg-red-500/10 text-red-400'
  if (value === 'high') return 'border-orange-500/40 bg-orange-500/10 text-orange-400'
  if (value === 'medium') return 'border-yellow-500/40 bg-yellow-500/10 text-yellow-400'
  if (value === 'low') return 'border-blue-500/40 bg-blue-500/10 text-blue-400'

  return 'border-slate-600 bg-slate-800 text-slate-300'
}

function formatDetector(detector) {
  if (!detector) return 'Security Finding'

  return detector
    .replaceAll('_', ' ')
    .replaceAll('-', ' ')
    .replace(/\b\w/g, (letter) => letter.toUpperCase())
}

export default App
