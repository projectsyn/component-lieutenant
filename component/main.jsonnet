// main template for lieutenant
local kap = import 'lib/kapitan.libjsonnet';
local kube = import 'lib/kube.libjsonnet';
local inv = kap.inventory();
// The hiera parameters for the component
local params = inv.parameters.lieutenant;
local policyName = 'lieutenant-tenant-immutability-' + params.namespace;

{
  '01_namespace': kube.Namespace(params.namespace),
} + if params.cluster_validate_update_policy.enabled then {
  '02_cluster_validate_update_policy': {
    apiVersion: 'admissionregistration.k8s.io/v1',
    kind: 'ValidatingAdmissionPolicy',
    metadata: { name: policyName },
    spec: {
      failurePolicy: 'Fail',
      matchConstraints: {
        resourceRules: [ {
          apiGroups: [ 'syn.tools' ],
          apiVersions: [ 'v1alpha1' ],
          operations: [ 'UPDATE' ],
          resources: [ 'clusters', 'gitrepos' ],
        } ],
      },
      validations: [
        {
          expression: "!(has(oldObject.metadata.labels) && 'syn.tools/tenant' in oldObject.metadata.labels) || (has(object.metadata.labels) && 'syn.tools/tenant' in object.metadata.labels && object.metadata.labels['syn.tools/tenant'] == oldObject.metadata.labels['syn.tools/tenant'])",
          message: 'metadata.labels["syn.tools/tenant"] is immutable once set',
        },
        {
          expression: "!has(oldObject.spec) || !has(oldObject.spec.tenantRef) || !has(oldObject.spec.tenantRef.name) || oldObject.spec.tenantRef.name == '' || (has(object.spec) && has(object.spec.tenantRef) && has(object.spec.tenantRef.name) && object.spec.tenantRef.name == oldObject.spec.tenantRef.name)",
          message: 'spec.tenantRef.name is immutable once set',
        },
        {
          expression: "request.resource.resource != 'clusters' || (has(oldObject.spec.gitRepoURL) == has(object.spec.gitRepoURL) && (!has(oldObject.spec.gitRepoURL) || oldObject.spec.gitRepoURL == object.spec.gitRepoURL)) || authorizer.group('syn.tools').resource('clusters').subresource('gitrepo').namespace(request.namespace).name(request.name).check('update').allowed()",
          message: 'spec.gitRepoURL may only be updated with clusters/gitrepo permission',
        },
        {
          expression: "request.resource.resource != 'clusters' || (has(oldObject.spec.gitRepoTemplate) == has(object.spec.gitRepoTemplate) && (!has(oldObject.spec.gitRepoTemplate) || oldObject.spec.gitRepoTemplate == object.spec.gitRepoTemplate)) || authorizer.group('syn.tools').resource('clusters').subresource('gitrepo').namespace(request.namespace).name(request.name).check('update').allowed()",
          message: 'spec.gitRepoTemplate may only be updated with clusters/gitrepo permission',
        },
      ],
    },
  },
  '03_cluster_validate_update_policy_binding': {
    apiVersion: 'admissionregistration.k8s.io/v1',
    kind: 'ValidatingAdmissionPolicyBinding',
    metadata: { name: policyName },
    spec: {
      policyName: policyName,
      validationActions: [ 'Deny' ],
      matchResources: {
        namespaceSelector: {
          matchLabels: { 'kubernetes.io/metadata.name': params.namespace },
        },
      },
    },
  },
} else {}
